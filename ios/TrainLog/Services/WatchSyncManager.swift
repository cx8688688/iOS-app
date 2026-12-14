import Foundation
import SwiftData
import WatchConnectivity

final class WatchSyncManager: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var isSupported = WCSession.isSupported()
    @Published private(set) var isPaired = false
    @Published private(set) var isReachable = false
    @Published private(set) var lastSyncedAt: Date?

    @Published private(set) var syncStatus = "等待手表连接"
    var onCommandReceived: ((WatchActionCommand) -> Void)? {
        didSet {
            guard let handler = onCommandReceived else { return }
            let waiting = bufferedCommands
            bufferedCommands.removeAll()
            for command in waiting { handler(command) }
        }
    }

    private var bufferedCommands: [WatchActionCommand] = []
    private var cachedTemplates: [WatchTemplateSummary]?
    private var cachedSession: WatchSessionSnapshot?
    private static let finishedIDsKey = "trainlog.watch.finishedIDs.v1"
    private var finishedIDs = (UserDefaults.standard.stringArray(forKey: WatchSyncManager.finishedIDsKey) ?? [])
        .compactMap { UUID(uuidString: $0) }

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
        sendEnvelope()
    }

    func syncActiveSession(_ session: WorkoutSession, restEndDate: Date?, acknowledging editID: UUID? = nil) {
        guard session.status == .inProgress else { return }
        var snapshot = Self.makeSnapshot(from: session, restEndDate: restEndDate)
        snapshot.editID = editID ?? (cachedSession?.sessionId == session.id ? cachedSession?.editID : nil)
        cachedSession = snapshot
        sendEnvelope()
    }

    func hasEnded(_ id: UUID) -> Bool {
        finishedIDs.contains(id)
    }

    func endSession(_ id: UUID) {
        if cachedSession?.sessionId == id { cachedSession = nil }
        if finishedIDs.last != id {
            finishedIDs.removeAll { $0 == id }
            finishedIDs.append(id)
            if finishedIDs.count > 64 { finishedIDs.removeFirst(finishedIDs.count - 64) }
            UserDefaults.standard.set(finishedIDs.map(\.uuidString), forKey: Self.finishedIDsKey)
        }
        sendEnvelope()
    }

    private func sendEnvelope() {
        guard let cachedTemplates else { return }
        guard WCSession.isSupported() else {
            syncStatus = "当前设备不支持 Apple Watch"
            return
        }
        let wc = WCSession.default
        guard wc.activationState == .activated else {
            syncStatus = "正在连接，激活后会再次尝试"
            return
        }
        guard wc.isPaired, wc.isWatchAppInstalled else {
            syncStatus = wc.isPaired ? "请先在手表安装 Vigor" : "尚未配对 Apple Watch"
            return
        }
        let now = Date()
        let envelope = WatchContextEnvelope(
            activeSession: cachedSession, templates: cachedTemplates, sentAt: now,
            endedSessionId: finishedIDs.last, sentTimestamp: now.timeIntervalSince1970, finishedIDs: finishedIDs
        )
        do {
            let payload = try WatchSyncCodec.encodeEnvelope(envelope)
            try wc.updateApplicationContext(payload)
            if wc.isReachable { wc.sendMessage(payload, replyHandler: nil, errorHandler: nil) }
            lastSyncedAt = now
            syncStatus = "\(cachedTemplates.count) 套模板已交给系统，手表接收时间取决于连接状态。"
        } catch {
            syncStatus = "手表同步失败，请稍后重试。"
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
                        isCompleted: set.isCompleted,
                        completedAt: set.completedAt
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
            updatedAt: now,
            templateId: session.templateId
        )
    }

    @discardableResult
    static func applyCommand(_ command: WatchActionCommand, to session: WorkoutSession, now: Date = Date()) -> Bool {
        guard session.status == .inProgress else { return false }
        switch command {
        case let .completeSet(sessionId, exerciseId, setId, weightKg, reps, type):
            guard session.id == sessionId,
                  let exercise = session.exercises.first(where: { $0.id == exerciseId }),
                  let set = exercise.sets.first(where: { $0.id == setId }), !set.isCompleted,
                  weightKg.map(AIDraftParser.isValidNumber) ?? true,
                  reps.map({ $0 >= 0 && $0 <= Int32.max }) ?? true else {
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

        case .startTemplate, .syncProgress, .syncCompletedSession:
            return false
        }
    }

    static func materializeCompletedSession(from snapshot: WatchSessionSnapshot) -> WorkoutSession {
        let session = WorkoutSession(
            id: snapshot.sessionId, templateId: snapshot.templateId,
            title: snapshot.title, startedAt: snapshot.startedAt, notes: "由 Apple Watch 记录"
        )
        merge(snapshot, into: session, completed: true, isNew: true)
        return session
    }

    @discardableResult
    private static func merge(
        _ snapshot: WatchSessionSnapshot, into session: WorkoutSession, completed: Bool, isNew: Bool
    ) -> Bool {
        guard session.id == snapshot.sessionId, session.status == .inProgress else { return false }
        let changed = snapshot.changedSetIDs.map { Set($0) }
        for source in snapshot.exercises {
            let exercise: ExerciseEntry
            if let current = session.exercises.first(where: { $0.id == source.id }) {
                exercise = current
            } else {
                guard isNew || source.sets.contains(where: { changed?.contains($0.id) ?? $0.isCompleted }) else { continue }
                exercise = ExerciseEntry(
                    id: source.id, order: session.exercises.count,
                    name: source.name, defaultRestSeconds: source.defaultRestSeconds
                )
                session.exercises.append(exercise)
            }
            for row in source.sets {
                if !isNew, let changed, !changed.contains(row.id) { continue }
                if let weight = row.weightKg, !AIDraftParser.isValidNumber(weight) { continue }
                if let reps = row.reps, reps < 0 || reps > Int32.max { continue }
                let target: SetEntry
                if let current = exercise.sets.first(where: { $0.id == row.id }) {
                    guard row.isCompleted, !current.isCompleted else { continue }
                    target = current
                } else {
                    target = SetEntry(id: row.id, order: exercise.sets.count, restSeconds: exercise.defaultRestSeconds)
                    exercise.sets.append(target)
                }
                target.weightKg = row.weightKg
                target.reps = row.reps
                target.type = SetType(rawValue: row.type.rawValue) ?? .working
                target.isCompleted = row.isCompleted
                target.completedAt = row.isCompleted ? (row.completedAt ?? snapshot.updatedAt) : nil
            }
        }
        if completed {
            session.endedAt = max(session.startedAt, snapshot.updatedAt)
            session.status = .completed
        }
        return true
    }

    @MainActor
    static func receive(
        _ snapshot: WatchSessionSnapshot, completed: Bool, in context: ModelContext
    ) throws -> WorkoutSession? {
        let sessionID = snapshot.sessionId
        let lookup = FetchDescriptor<WorkoutSession>(predicate: #Predicate { $0.id == sessionID })
        let existing = try context.fetch(lookup).first
        if let existing, existing.status == .completed { return existing }
        if existing == nil && !completed {
            let active = FetchDescriptor<WorkoutSession>(predicate: #Predicate { $0.statusRaw == "inProgress" })
            guard try context.fetchCount(active) == 0 else { return nil }
        }
        if let existing {
            try RecordStore.commit(in: context) {
                merge(snapshot, into: existing, completed: completed, isNew: false)
            }
            return existing
        }
        let session: WorkoutSession
        if completed {
            session = materializeCompletedSession(from: snapshot)
        } else {
            session = WorkoutSession(
                id: sessionID, templateId: snapshot.templateId, title: snapshot.title,
                startedAt: snapshot.startedAt, notes: "由 Apple Watch 记录"
            )
            merge(snapshot, into: session, completed: false, isNew: true)
        }
        try RecordStore.commit(in: context) { context.insert(session) }
        return session
    }

    private func receiveCommand(_ command: WatchActionCommand) {
        DispatchQueue.main.async {
            if let handler = self.onCommandReceived { handler(command) }
            else { self.bufferedCommands.append(command) }
        }
    }

    // MARK: - WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async {
            guard activationState == .activated else {
                self.syncStatus = "手表连接未激活，请稍后重试。"
                return
            }
            self.isPaired = session.isPaired
            self.isReachable = session.isReachable
            self.sendEnvelope()
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isReachable = session.isReachable
            if session.isReachable { self.sendEnvelope() }
        }
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isPaired = session.isPaired
            self.sendEnvelope()
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        if let command = WatchSyncCodec.decodeCommand(from: message) {
            receiveCommand(command)
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        if let command = WatchSyncCodec.decodeCommand(from: applicationContext) {
            receiveCommand(command)
        }
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        if let command = WatchSyncCodec.decodeCommand(from: userInfo) {
            receiveCommand(command)
        }
    }
}
