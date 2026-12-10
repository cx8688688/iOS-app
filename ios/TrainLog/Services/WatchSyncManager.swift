import Foundation
import WatchConnectivity

final class WatchSyncManager: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var isSupported = WCSession.isSupported()
    @Published private(set) var isPaired = false
    @Published private(set) var isReachable = false
    @Published private(set) var lastSyncedAt: Date?

    var onCommandReceived: ((WatchActionCommand) -> Void)?

    private var cachedTemplates: [WatchTemplateSummary] = []

    override init() {
        super.init()
        activate()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    func syncTemplates(_ templates: [WorkoutTemplate]) {
        cachedTemplates = templates.map { template in
            let allSets = template.exercises.flatMap(\.sets)
            let warmup = allSets.filter { $0.type == .warmup }.count
            let working = allSets.count - warmup
            let exerciseSnapshots: [WatchExerciseSnapshot] = template.sortedExercises.map { ex in
                WatchExerciseSnapshot(
                    id: ex.id,
                    order: ex.order,
                    name: ex.name,
                    defaultRestSeconds: ex.defaultRestSeconds,
                    sets: ex.sortedSets.map { set in
                        WatchSetSnapshot(
                            id: set.id,
                            order: set.order,
                            type: WatchSetType(rawValue: set.typeRaw) ?? .working,
                            weightKg: set.targetWeightKg,
                            reps: set.targetReps,
                            isCompleted: false
                        )
                    }
                )
            }
            return WatchTemplateSummary(
                id: template.id,
                name: template.name,
                exerciseCount: template.exercises.count,
                workingSetCount: working,
                warmupSetCount: warmup,
                exercises: exerciseSnapshots
            )
        }
        sendEnvelope(activeSession: nil)
    }

    func syncActiveSession(_ session: WorkoutSession?, restEndDate: Date?) {
        let snapshot = session.map { Self.makeSnapshot(from: $0, restEndDate: restEndDate) }
        sendEnvelope(activeSession: snapshot)
    }

    private func sendEnvelope(activeSession: WatchSessionSnapshot?) {
        guard WCSession.isSupported() else { return }
        let wc = WCSession.default
        guard wc.activationState == .activated else { return }

        let envelope = WatchContextEnvelope(
            activeSession: activeSession,
            templates: cachedTemplates,
            sentAt: Date()
        )
        guard let payload = try? WatchSyncCodec.encodeEnvelope(envelope) else { return }

        try? wc.updateApplicationContext(payload)
        if wc.isReachable {
            wc.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        }

        DispatchQueue.main.async {
            self.lastSyncedAt = Date()
        }
    }

    static func makeSnapshot(from session: WorkoutSession, restEndDate: Date?, now: Date = Date()) -> WatchSessionSnapshot {
        let exercises: [WatchExerciseSnapshot] = session.sortedExercises.map { ex in
            WatchExerciseSnapshot(
                id: ex.id,
                order: ex.order,
                name: ex.name,
                defaultRestSeconds: ex.defaultRestSeconds,
                sets: ex.sortedSets.map { set in
                    WatchSetSnapshot(
                        id: set.id,
                        order: set.order,
                        type: WatchSetType(rawValue: set.typeRaw) ?? .working,
                        weightKg: set.weightKg,
                        reps: set.reps,
                        isCompleted: set.isCompleted
                    )
                }
            )
        }
        return WatchSessionSnapshot(
            sessionId: session.id,
            title: session.title,
            startedAt: session.startedAt,
            exercises: exercises,
            restEndDate: restEndDate,
            updatedAt: now
        )
    }

    @discardableResult
    static func applyCommand(_ command: WatchActionCommand, to session: WorkoutSession, now: Date = Date()) -> Bool {
        switch command {
        case let .completeSet(sessionId, exerciseId, setId, weightKg, reps, type):
            guard session.id == sessionId,
                  let exercise = session.exercises.first(where: { $0.id == exerciseId }),
                  let set = exercise.sets.first(where: { $0.id == setId }) else {
                return false
            }
            set.weightKg = weightKg
            set.reps = reps
            set.type = SetType(rawValue: type.rawValue) ?? .working
            set.isCompleted = true
            set.completedAt = now
            return true

        case let .addSet(sessionId, exerciseId):
            guard session.id == sessionId,
                  let exercise = session.exercises.first(where: { $0.id == exerciseId }) else {
                return false
            }
            _ = WorkoutEngine.addSet(to: exercise)
            return true

        case let .finishSession(sessionId):
            guard session.id == sessionId else { return false }
            session.endedAt = now
            session.status = .completed
            return true

        case .startTemplate, .syncCompletedSession:
            return false
        }
    }

    static func materializeCompletedSession(from snapshot: WatchSessionSnapshot, now: Date = Date()) -> WorkoutSession {
        let session = WorkoutSession(
            id: snapshot.sessionId,
            templateId: nil,
            title: snapshot.title,
            startedAt: snapshot.startedAt,
            endedAt: snapshot.updatedAt > snapshot.startedAt ? snapshot.updatedAt : now,
            status: .completed,
            notes: "由 Apple Watch 离线记录并同步"
        )
        session.exercises = snapshot.exercises.enumerated().map { exIdx, exSnap in
            let entry = ExerciseEntry(
                id: exSnap.id,
                order: exIdx,
                name: exSnap.name,
                defaultRestSeconds: exSnap.defaultRestSeconds
            )
            entry.session = session
            entry.sets = exSnap.sets.enumerated().map { setIdx, setSnap in
                let set = SetEntry(
                    id: setSnap.id,
                    order: setIdx,
                    type: SetType(rawValue: setSnap.type.rawValue) ?? .working,
                    weightKg: setSnap.weightKg,
                    reps: setSnap.reps,
                    restSeconds: exSnap.defaultRestSeconds,
                    isCompleted: setSnap.isCompleted,
                    completedAt: setSnap.isCompleted ? snapshot.updatedAt : nil
                )
                set.exercise = entry
                return set
            }
            return entry
        }
        return session
    }

    // MARK: - WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async {
            self.isPaired = session.isPaired
            self.isReachable = session.isReachable
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isReachable = session.isReachable
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        if let command = WatchSyncCodec.decodeCommand(from: message) {
            DispatchQueue.main.async {
                self.onCommandReceived?(command)
            }
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        if let command = WatchSyncCodec.decodeCommand(from: applicationContext) {
            DispatchQueue.main.async {
                self.onCommandReceived?(command)
            }
        }
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        if let command = WatchSyncCodec.decodeCommand(from: userInfo) {
            DispatchQueue.main.async {
                self.onCommandReceived?(command)
            }
        }
    }
}
