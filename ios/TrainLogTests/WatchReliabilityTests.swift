import Foundation
import SwiftData
import XCTest
@testable import TrainLog

final class WatchReliabilityTests: XCTestCase {
    func testEnvelopeProtectsPendingChangesAndAcceptsOnlyMatchingFinish() throws {
        let session = WorkoutEngine.startSession(from: WorkoutEngine.sampleTemplates()[0])
        let now = Date(timeIntervalSince1970: 1_790_000_000.625)
        var local = WatchSyncManager.makeSnapshot(from: session, restEndDate: nil, now: now)
        var message = WatchContextEnvelope(activeSession: nil, templates: [], sentAt: now)
        XCTAssertFalse(message.canReplace(local, lastFinishedID: nil))
        message.endedSessionId = UUID()
        XCTAssertFalse(message.canReplace(local, lastFinishedID: nil))
        message.activeSession = local
        let rowID = local.exercises[0].sets[0].id
        local.recordEdit(setID: rowID)
        XCTAssertFalse(message.canReplace(local, lastFinishedID: nil))
        message.activeSession = local
        XCTAssertTrue(message.canReplace(local, lastFinishedID: nil))
        local.recordEdit(setID: rowID)
        XCTAssertEqual(local.changedSetIDs, [rowID])
        XCTAssertFalse(message.canReplace(local, lastFinishedID: nil))
        XCTAssertFalse(message.canReplace(nil, lastFinishedID: local.sessionId))
        let other = WorkoutEngine.startSession(from: WorkoutEngine.sampleTemplates()[1])
        message.activeSession = WatchSyncManager.makeSnapshot(from: other, restEndDate: nil)
        XCTAssertFalse(message.canReplace(local, lastFinishedID: nil))
        message.finishedIDs = [local.sessionId]
        message.sentTimestamp = now.timeIntervalSince1970
        let decoded = try XCTUnwrap(WatchSyncCodec.decodeEnvelope(from: WatchSyncCodec.encodeEnvelope(message)))
        XCTAssertEqual(decoded.timestamp, now.timeIntervalSince1970, accuracy: 0.001)
        XCTAssertTrue(decoded.canReplace(local, lastFinishedID: nil))
        message.activeSession = nil
        XCTAssertTrue(message.canReplace(local, lastFinishedID: nil))
        let command = try WatchSyncCodec.encodeCommand(.syncProgress(local))
        guard case let .syncProgress(roundTrip)? = WatchSyncCodec.decodeCommand(from: command) else {
            return XCTFail("Expected progress")
        }
        XCTAssertEqual(roundTrip.editID, local.editID)
        XCTAssertEqual(roundTrip.templateId, session.templateId)
        XCTAssertEqual(roundTrip.changedSetIDs, [rowID])
    }

    @MainActor
    func testOfflineChangesMergeByIDWithoutDuplicatingOrOverwritingCompletedSets() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let session = WorkoutEngine.startSession(from: WorkoutEngine.sampleTemplates()[0])
        context.insert(session)
        try context.save()
        let exercise = session.sortedExercises[0]
        let row = exercise.sortedSets[0]
        let initialCount = exercise.sets.count
        let addedOnPhone = WorkoutEngine.addSet(to: exercise)
        try context.save()
        XCTAssertEqual(exercise.sets.count, initialCount + 1)
        XCTAssertEqual(addedOnPhone.exercise?.id, exercise.id)
        var offline = WatchSyncManager.makeSnapshot(from: session, restEndDate: nil)
        row.weightKg = 31
        row.isCompleted = true
        let localSecond = exercise.sortedSets[1]
        localSecond.weightKg = 17
        try context.save()

        offline.exercises[0].sets[0].weightKg = 99
        offline.exercises[0].sets[0].isCompleted = true
        offline.recordEdit(setID: row.id)
        let watchID = offline.exercises[0].sets[2].id
        offline.exercises[0].sets[2].weightKg = 42.5
        offline.exercises[0].sets[2].isCompleted = true
        offline.exercises[0].sets[2].completedAt = session.startedAt
        offline.recordEdit(setID: watchID)
        let extra = WatchSetSnapshot(
            id: UUID(), order: initialCount + 1, type: .dropset, weightKg: nil, reps: nil, isCompleted: false
        )
        offline.exercises[0].sets.append(extra)
        offline.recordEdit(setID: extra.id)
        for _ in 0..<2 {
            _ = try WatchSyncManager.receive(offline, completed: false, in: context)
        }
        XCTAssertEqual(row.weightKg, 31)
        XCTAssertEqual(localSecond.weightKg, 17)
        XCTAssertEqual(exercise.sets.first { $0.id == watchID }?.weightKg, 42.5)
        XCTAssertEqual(exercise.sets.first { $0.id == watchID }?.completedAt, session.startedAt)
        XCTAssertEqual(exercise.sets.count, initialCount + 2)
        XCTAssertEqual(exercise.sets.filter { $0.id == extra.id }.count, 1)
        XCTAssertNil(exercise.sets.first { $0.id == extra.id }?.weightKg)
        offline.updatedAt = session.startedAt.addingTimeInterval(600)
        for _ in 0..<2 {
            _ = try WatchSyncManager.receive(offline, completed: true, in: context)
        }
        offline.updatedAt = session.startedAt.addingTimeInterval(1200)
        _ = try WatchSyncManager.receive(offline, completed: false, in: context)
        XCTAssertEqual(session.endedAt, session.startedAt.addingTimeInterval(600))
        XCTAssertEqual(session.status, .completed)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<WorkoutSession>()), 1)
    }

    @MainActor
    func testPhoneWorkoutCanCoexistWithFinishedWatchWorkoutButNotAnotherLiveOne() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let templates = WorkoutEngine.sampleTemplates()
        var first = WatchSyncManager.makeSnapshot(from: WorkoutEngine.startSession(from: templates[0]), restEndDate: nil)
        first.recordEdit()
        let other = WatchSyncManager.makeSnapshot(from: WorkoutEngine.startSession(from: templates[1]), restEndDate: nil)
        let active = try XCTUnwrap(WatchSyncManager.receive(first, completed: false, in: context))
        XCTAssertEqual(active.exercises.count, 2)
        XCTAssertEqual(active.sortedExercises.first?.sets.count, 5)
        XCTAssertNil(try WatchSyncManager.receive(other, completed: false, in: context))
        for _ in 0..<2 {
            let finished = try XCTUnwrap(WatchSyncManager.receive(other, completed: true, in: context))
            XCTAssertEqual(finished.status, .completed)
            XCTAssertEqual(finished.templateId, templates[1].id)
            XCTAssertEqual(finished.sortedExercises.first?.sets.count, 4)
        }
        XCTAssertEqual(active.status, .inProgress)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<WorkoutSession>()), 2)
    }

    @MainActor
    func testFinishingFiltersHistoryAfterOptionalTemplateUpdateAndIsIdempotent() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let template = WorkoutEngine.sampleTemplates()[1]
        let session = WorkoutEngine.startSession(from: template)
        context.insert(template)
        context.insert(session)
        try context.save()
        let first = session.sortedExercises[0].sortedSets[0]
        first.isCompleted = true
        first.reps = 13
        let end = session.startedAt.addingTimeInterval(900)
        XCTAssertThrowsError(try WorkoutEngine.finish(
            session, discardIncompleteSets: true, update: WorkoutEngine.sampleTemplates()[0], in: context
        ))
        XCTAssertEqual(session.status, .inProgress)
        XCTAssertEqual(session.sortedExercises.first?.sets.count, 4)
        try WorkoutEngine.finish(session, discardIncompleteSets: true, update: template, in: context, now: end)
        try WorkoutEngine.finish(session, discardIncompleteSets: true, update: template, in: context, now: end.addingTimeInterval(5))
        let reader = ModelContext(container)
        let saved = try XCTUnwrap(reader.fetch(FetchDescriptor<WorkoutSession>()).first)
        let updated = try XCTUnwrap(reader.fetch(FetchDescriptor<WorkoutTemplate>()).first)
        XCTAssertEqual(saved.endedAt, end)
        XCTAssertEqual(saved.status, .completed)
        XCTAssertEqual(saved.sortedExercises.first?.sets.count, 1)
        XCTAssertEqual(updated.sortedExercises.first?.sets.count, 4)
        XCTAssertEqual(updated.sortedExercises.first?.sortedSets.first?.targetReps, 13)
        XCTAssertEqual(try reader.fetchCount(FetchDescriptor<TemplateSet>()), 4)
        XCTAssertEqual(try reader.fetchCount(FetchDescriptor<SetEntry>()), 1)
    }

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: WorkoutSession.self, ExerciseEntry.self, SetEntry.self,
            WorkoutTemplate.self, TemplateExercise.self, TemplateSet.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }
}
