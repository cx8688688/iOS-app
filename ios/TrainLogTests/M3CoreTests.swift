import XCTest
@testable import TrainLog

final class M3CoreTests: XCTestCase {
    func testWatchSyncCodecRoundtripForEnvelopeAndCommand() throws {
        let template = WorkoutEngine.sampleTemplates().first!
        let session = WorkoutEngine.startSession(from: template)
        let snapshot = WatchSyncManager.makeSnapshot(from: session, restEndDate: Date().addingTimeInterval(90))
        let summary = WatchTemplateSummary(
            id: template.id,
            name: template.name,
            exerciseCount: template.exercises.count,
            workingSetCount: 6,
            warmupSetCount: 3
        )

        let envelope = WatchContextEnvelope(activeSession: snapshot, templates: [summary], sentAt: Date())
        let encoded = try WatchSyncCodec.encodeEnvelope(envelope)
        let decoded = WatchSyncCodec.decodeEnvelope(from: encoded)

        XCTAssertEqual(decoded?.activeSession?.sessionId, session.id)
        XCTAssertEqual(decoded?.activeSession?.exercises.count, snapshot.exercises.count)
        XCTAssertEqual(decoded?.templates.first?.name, template.name)

        let firstEx = session.sortedExercises[0]
        let firstSet = firstEx.sortedSets[0]
        let command = WatchActionCommand.completeSet(
            sessionId: session.id,
            exerciseId: firstEx.id,
            setId: firstSet.id,
            weightKg: 25,
            reps: 12,
            type: .warmup
        )
        let encodedCmd = try WatchSyncCodec.encodeCommand(command)
        let decodedCmd = WatchSyncCodec.decodeCommand(from: encodedCmd)
        XCTAssertEqual(decodedCmd, command)
    }

    func testWatchSyncApplyCommandUpdatesSessionSetAndAddsSet() {
        let template = WorkoutEngine.sampleTemplates().first!
        let session = WorkoutEngine.startSession(from: template)
        let firstEx = session.sortedExercises[0]
        let firstSet = firstEx.sortedSets[0]
        let initialCount = firstEx.sets.count

        let completeCmd = WatchActionCommand.completeSet(
            sessionId: session.id,
            exerciseId: firstEx.id,
            setId: firstSet.id,
            weightKg: 22.5,
            reps: 15,
            type: .working
        )
        XCTAssertTrue(WatchSyncManager.applyCommand(completeCmd, to: session))
        XCTAssertTrue(firstSet.isCompleted)
        XCTAssertEqual(firstSet.weightKg, 22.5)
        XCTAssertEqual(firstSet.reps, 15)
        XCTAssertEqual(firstSet.type, .working)

        let addCmd = WatchActionCommand.addSet(sessionId: session.id, exerciseId: firstEx.id)
        XCTAssertTrue(WatchSyncManager.applyCommand(addCmd, to: session))
        XCTAssertEqual(firstEx.sets.count, initialCount + 1)

        let offlineSnap = WatchSyncManager.makeSnapshot(from: session, restEndDate: nil)
        let materialized = WatchSyncManager.materializeCompletedSession(from: offlineSnap)
        XCTAssertEqual(materialized.id, session.id)
        XCTAssertEqual(materialized.status, .completed)
        XCTAssertEqual(materialized.sortedExercises.first?.sortedSets.count, initialCount + 1)
    }

    @MainActor
    func testHealthKitEffectiveBurnPrefersRealDataAndFallsBackGracefully() {
        let withHK = HealthKitService.effectiveWorkoutBurnKcal(healthKitActiveBurn: 420.6, estimatedSessionBurn: 210)
        XCTAssertEqual(withHK.kcal, 421)
        XCTAssertEqual(withHK.sourceLabel, "苹果健康")

        let withoutHK = HealthKitService.effectiveWorkoutBurnKcal(healthKitActiveBurn: nil, estimatedSessionBurn: 210)
        XCTAssertEqual(withoutHK.kcal, 210)
        XCTAssertEqual(withoutHK.sourceLabel, "训练估算")

        let zeroHK = HealthKitService.effectiveWorkoutBurnKcal(healthKitActiveBurn: 0, estimatedSessionBurn: 185)
        XCTAssertEqual(zeroHK.kcal, 185)
        XCTAssertEqual(zeroHK.sourceLabel, "训练估算")
    }

    func testTemplateLibraryCoversGymAndHomeScenesWithWarmups() {
        let gym = TemplateLibrary.templates(for: .gym)
        let home = TemplateLibrary.templates(for: .home)

        XCTAssertGreaterThanOrEqual(gym.count, 5)
        XCTAssertGreaterThanOrEqual(home.count, 3)

        let push = gym.first!.builder()
        let hasWarmup = push.exercises.flatMap(\.sets).contains { $0.type == .warmup }
        let hasWorking = push.exercises.flatMap(\.sets).contains { $0.type == .working }
        XCTAssertTrue(hasWarmup)
        XCTAssertTrue(hasWorking)
    }

    func testPersonalAssessmentDetectsFatigueFromLowSleepAndHighRHR() {
        let profile = BodyProfile(sex: .male, age: 25, heightCm: 175, weightKg: 70, activityLevel: .sedentary, dietGoal: .cut)
        let budget = NutritionCalculator.calculateDailyBudget(profile: profile, todayWorkoutBurnKcal: 200, todayConsumedKcal: 1500)

        let fatiguedHealth = HealthSnapshot(
            todayActiveBurnKcal: 400,
            sevenDayAvgActiveBurnKcal: 650,
            lastNightSleepHours: 5.0,
            restingHeartRateBPM: 82,
            latestWeightKg: 70
        )
        let fatigued = PersonalAssessmentEngine.evaluate(
            health: fatiguedHealth,
            weeklyWorkoutCount: 5,
            budget: budget,
            profile: profile
        )
        XCTAssertEqual(fatigued.level, .fatigued)
        XCTAssertLessThan(fatigued.score, 65)

        let optimalHealth = HealthSnapshot(
            todayActiveBurnKcal: 300,
            sevenDayAvgActiveBurnKcal: 350,
            lastNightSleepHours: 8.0,
            restingHeartRateBPM: 58,
            latestWeightKg: 70
        )
        let optimal = PersonalAssessmentEngine.evaluate(
            health: optimalHealth,
            weeklyWorkoutCount: 3,
            budget: budget,
            profile: profile
        )
        XCTAssertEqual(optimal.level, .optimal)
        XCTAssertGreaterThanOrEqual(optimal.score, 82)
    }
}
