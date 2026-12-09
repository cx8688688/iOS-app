import XCTest
@testable import TrainLog

final class WorkoutEngineTests: XCTestCase {
    func testStartSessionDeepCopiesTemplateWithoutMutatingOriginal() {
        let template = WorkoutEngine.sampleTemplates().first!
        let originalFirstSetWeight = template.sortedExercises[0].sortedSets[2].targetWeightKg

        let session = WorkoutEngine.startSession(from: template)
        XCTAssertEqual(session.templateId, template.id)
        XCTAssertEqual(session.sortedExercises.count, template.sortedExercises.count)

        session.sortedExercises[0].sortedSets[2].weightKg = 65
        session.sortedExercises[0].sortedSets[2].type = .failure

        XCTAssertEqual(template.sortedExercises[0].sortedSets[2].targetWeightKg, originalFirstSetWeight)
        XCTAssertEqual(template.sortedExercises[0].sortedSets[2].type, .working)
    }

    func testCalculateStatsExcludesWarmupSetsFromWorkingVolume() {
        let session = WorkoutSession(title: "胸部训练")
        let bench = ExerciseEntry(order: 0, name: "杠铃卧推")
        bench.session = session

        let warmup = SetEntry(order: 0, type: .warmup, weightKg: 20, reps: 15, isCompleted: true)
        let working1 = SetEntry(order: 1, type: .working, weightKg: 60, reps: 8, isCompleted: true)
        let working2 = SetEntry(order: 2, type: .working, weightKg: 60, reps: 6, isCompleted: true)
        let missingWeight = SetEntry(order: 3, type: .working, weightKg: nil, reps: 10, isCompleted: true)
        let incomplete = SetEntry(order: 4, type: .working, weightKg: 60, reps: 8, isCompleted: false)

        for set in [warmup, working1, working2, missingWeight, incomplete] {
            set.exercise = bench
        }
        bench.sets = [warmup, working1, working2, missingWeight, incomplete]
        session.exercises = [bench]

        let stats = WorkoutEngine.calculateStats(for: session)
        XCTAssertEqual(stats.workingVolumeKg, 60 * 8 + 60 * 6, accuracy: 0.001)
        XCTAssertEqual(stats.completedWorkingSets, 3)
        XCTAssertEqual(stats.completedWarmupSets, 1)
        XCTAssertEqual(stats.totalCompletedSets, 4)
        XCTAssertEqual(stats.incompleteSets, 1)
    }

    func testHasChangesAndApplySessionChangesToTemplate() {
        let template = WorkoutEngine.sampleTemplates().first!
        let session = WorkoutEngine.startSession(from: template)

        XCTAssertFalse(WorkoutEngine.hasChanges(session: session, comparedTo: template))

        let firstExercise = session.sortedExercises[0]
        let added = WorkoutEngine.addSet(to: firstExercise)
        added.weightKg = 62.5
        added.reps = 6
        added.type = .failure

        XCTAssertTrue(WorkoutEngine.hasChanges(session: session, comparedTo: template))

        WorkoutEngine.applySessionChanges(session, to: template)
        XCTAssertFalse(WorkoutEngine.hasChanges(session: session, comparedTo: template))
        XCTAssertEqual(template.sortedExercises[0].sortedSets.last?.targetWeightKg, 62.5)
        XCTAssertEqual(template.sortedExercises[0].sortedSets.last?.type, .failure)
    }

    func testNextIncompleteSetAndAnnouncementFormatting() {
        let template = WorkoutEngine.sampleTemplates().first!
        let session = WorkoutEngine.startSession(from: template)

        session.sortedExercises[0].sortedSets[0].isCompleted = true
        let next = WorkoutEngine.nextIncompleteSet(in: session)

        XCTAssertEqual(next?.exerciseName, "杠铃平板卧推")
        XCTAssertEqual(next?.setType, .warmup)
        XCTAssertEqual(next?.weightKg, 40)
        XCTAssertEqual(next?.reps, 8)

        let announcement = AudioCueService.formatNextSetAnnouncement(next)
        XCTAssertEqual(announcement, "休息结束，下一组，杠铃平板卧推，热身组，40 公斤，8 次")

        let partial = NextSetInfo(exerciseName: "引体向上", setType: .working, weightKg: nil, reps: 10)
        XCTAssertEqual(
            AudioCueService.formatNextSetAnnouncement(partial),
            "休息结束，下一组，引体向上，正式组，10 次"
        )
    }
}
