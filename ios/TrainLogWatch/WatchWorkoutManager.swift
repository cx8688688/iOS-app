import Foundation
import HealthKit
import WatchConnectivity
import WatchKit

final class WatchWorkoutManager: NSObject, ObservableObject, WCSessionDelegate, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    @Published private(set) var activeSession: WatchSessionSnapshot? {
        didSet {
            if let activeSession, let data = try? JSONEncoder().encode(activeSession) {
                UserDefaults.standard.set(data, forKey: activeKey)
            } else if activeSession == nil {
                UserDefaults.standard.removeObject(forKey: activeKey)
            }
        }
    }
    @Published private(set) var pendingFinishes: [WatchSessionSnapshot] = []
    @Published private(set) var syncError: String?
    @Published private(set) var healthMessage: String?
    @Published var templates: [WatchTemplateSummary] = []
    @Published var heartRateBPM: Double = 0
    @Published var activeCalories: Double = 0
    @Published var isPhoneReachable = false
    @Published var restRemainingSeconds: Int = 0
    @Published var isResting = false

    private let healthStore = HKHealthStore()
    private var requestedSessionID: UUID?
    private var workoutSession: HKWorkoutSession?
    private var workoutBuilder: HKLiveWorkoutBuilder?
    private var stoppingHealthWorkout = false
    private var restTimer: Timer?
    private var restEndDate: Date?
    private let activeKey = "trainlog.watch.active.v2"
    private let pendingKey = "trainlog.watch.pending.v2"
    private let lastFinishedKey = "trainlog.watch.lastFinished.v2"
    private var envelopeTimestamp: TimeInterval = 0
    private var lastFinishedID: UUID?
    private let cachedTemplatesKey = "trainlog.watch.cachedTemplates.v1"

    override init() {
        super.init()
        loadCachedTemplates()
        if let value = UserDefaults.standard.string(forKey: lastFinishedKey) {
            lastFinishedID = UUID(uuidString: value)
        }
        if let data = UserDefaults.standard.data(forKey: pendingKey) {
            pendingFinishes = (try? JSONDecoder().decode([WatchSessionSnapshot].self, from: data)) ?? []
        }
        if let data = UserDefaults.standard.data(forKey: activeKey),
           let saved = try? JSONDecoder().decode(WatchSessionSnapshot.self, from: data),
           saved.sessionId != lastFinishedID, !pendingFinishes.contains(where: { $0.sessionId == saved.sessionId }) {
            activeSession = saved
            if let end = saved.restEndDate, end > Date() { startRestCountdown(until: end) }
        }
        if WCSession.isSupported() {
            let wc = WCSession.default
            wc.delegate = self
            wc.activate()
        }
    }

    private func loadCachedTemplates() {
        guard let data = UserDefaults.standard.data(forKey: cachedTemplatesKey),
              let decoded = try? JSONDecoder().decode([WatchTemplateSummary].self, from: data) else {
            return
        }
        templates = decoded
    }

    private func saveCachedTemplates(_ list: [WatchTemplateSummary]) {
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: cachedTemplatesKey)
        }
    }

    func requestHealthAuthorizationAndStart() {
        guard let currentID = activeSession?.sessionId, requestedSessionID != currentID,
              workoutSession == nil else { return }
        requestedSessionID = currentID
        healthMessage = nil
        guard HKHealthStore.isHealthDataAvailable() else {
            healthMessage = "此设备无法记录健康训练，仍可逐组记录。"
            return
        }
        var readTypes: Set<HKObjectType> = []
        if let hr = HKQuantityType.quantityType(forIdentifier: .heartRate) {
            readTypes.insert(hr)
        }
        if let energy = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
            readTypes.insert(energy)
        }
        let shareTypes: Set<HKSampleType> = [HKObjectType.workoutType()]

        healthStore.requestAuthorization(toShare: shareTypes, read: readTypes) { [weak self] success, _ in
            DispatchQueue.main.async {
                guard let self, self.activeSession?.sessionId == currentID else { return }
                guard success, self.healthStore.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else {
                    self.healthMessage = "未获得健康训练写入权限，仍可逐组记录。"
                    return
                }
                self.startHKWorkoutIfNeeded()
            }
        }
    }

    private func startHKWorkoutIfNeeded() {
        guard workoutSession == nil else { return }
        let config = HKWorkoutConfiguration()
        config.activityType = .traditionalStrengthTraining
        config.locationType = .indoor

        do {
            let session = try HKWorkoutSession(healthStore: healthStore, configuration: config)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: config)
            session.delegate = self
            builder.delegate = self

            workoutSession = session
            workoutBuilder = builder

            let now = Date()
            session.startActivity(with: now)
            builder.beginCollection(withStart: now) { [weak self] success, _ in
                guard !success else { return }
                DispatchQueue.main.async {
                    self?.endHealthSession(session, problem: "健康采集未启动，仍可逐组记录。")
                }
            }
        } catch {
            workoutSession = nil
            workoutBuilder = nil
            healthMessage = "健康训练启动失败，仍可逐组记录。"
        }
    }

    private func stopHKWorkout() {
        guard let session = workoutSession, !stoppingHealthWorkout else { return }
        stoppingHealthWorkout = true
        heartRateBPM = 0
        activeCalories = 0
        session.stopActivity(with: Date())
    }

    private func endHealthSession(_ session: HKWorkoutSession, problem: String?) {
        guard session === workoutSession else { return }
        workoutSession = nil
        workoutBuilder = nil
        stoppingHealthWorkout = false
        heartRateBPM = 0
        activeCalories = 0
        healthMessage = problem
        if session.state != .ended { session.end() }
        if activeSession?.sessionId != requestedSessionID {
            requestHealthAuthorizationAndStart()
        }
    }

    private func saveStoppedWorkout(_ session: HKWorkoutSession, at date: Date) {
        guard session === workoutSession, let builder = workoutBuilder else { return }
        stoppingHealthWorkout = true
        workoutBuilder = nil
        builder.endCollection(withEnd: date) { [weak self] success, _ in
            guard success else {
                DispatchQueue.main.async {
                    self?.endHealthSession(session, problem: "健康采集结束失败，请检查健康 App。")
                }
                return
            }
            builder.finishWorkout { _, error in
                DispatchQueue.main.async {
                    self?.endHealthSession(session, problem: error == nil ? nil : "训练未能写入苹果健康，请检查权限和存储空间。")
                }
            }
        }
    }

    private func sendProgress() {
        guard let snapshot = activeSession, snapshot.editID != nil,
              WCSession.isSupported(), WCSession.default.activationState == .activated,
              WCSession.default.isReachable,
              let payload = try? WatchSyncCodec.encodeCommand(.syncProgress(snapshot)) else { return }
        WCSession.default.sendMessage(payload, replyHandler: nil) { [weak self] _ in
            DispatchQueue.main.async {
                guard self?.activeSession?.editID == snapshot.editID else { return }
                self?.syncError = "已保留在手表，连接后再同步。"
            }
        }
    }

    func retrySync() {
        guard WCSession.isSupported() else { return }
        let wc = WCSession.default
        guard wc.activationState == .activated else { return }
        let queued = Set(wc.outstandingUserInfoTransfers.compactMap { transfer -> UUID? in
            guard case let .syncCompletedSession(snapshot)? = WatchSyncCodec.decodeCommand(from: transfer.userInfo) else { return nil }
            return snapshot.sessionId
        })
        for snapshot in pendingFinishes {
            guard let payload = try? WatchSyncCodec.encodeCommand(.syncCompletedSession(snapshot)) else { continue }
            if !queued.contains(snapshot.sessionId) { wc.transferUserInfo(payload) }
            if wc.isReachable { wc.sendMessage(payload, replyHandler: nil, errorHandler: nil) }
        }
        sendProgress()
    }

    private func rememberFinish(_ id: UUID) {
        lastFinishedID = id
        UserDefaults.standard.set(id.uuidString, forKey: lastFinishedKey)
    }

    func startTemplate(_ template: WatchTemplateSummary) {
        guard activeSession == nil, !template.exercises.isEmpty else { return }
        syncError = nil
        let localExercises: [WatchExerciseSnapshot] = template.exercises.enumerated().map { exIdx, ex in
            WatchExerciseSnapshot(
                id: UUID(),
                order: exIdx,
                name: ex.name,
                defaultRestSeconds: ex.defaultRestSeconds,
                sets: ex.sets.enumerated().map { setIdx, set in
                    WatchSetSnapshot(
                        id: UUID(),
                        order: setIdx,
                        type: set.type,
                        weightKg: set.weightKg,
                        reps: set.reps,
                        isCompleted: false
                    )
                }
            )
        }
        var snapshot = WatchSessionSnapshot(
            sessionId: UUID(),
            title: template.name,
            startedAt: Date(),
            exercises: localExercises,
            restEndDate: nil,
            updatedAt: Date(),
            templateId: template.id
        )
        snapshot.recordEdit()
        activeSession = snapshot
        sendProgress()
        requestHealthAuthorizationAndStart()
    }

    func completeSet(exerciseIndex: Int, setIndex: Int, weightKg: Double?, reps: Int?, type: WatchSetType) {
        guard var snapshot = activeSession,
              snapshot.exercises.indices.contains(exerciseIndex),
              snapshot.exercises[exerciseIndex].sets.indices.contains(setIndex),
              !snapshot.exercises[exerciseIndex].sets[setIndex].isCompleted else {
            return
        }

        let exercise = snapshot.exercises[exerciseIndex]
        let set = exercise.sets[setIndex]

        snapshot.exercises[exerciseIndex].sets[setIndex].weightKg = weightKg
        snapshot.exercises[exerciseIndex].sets[setIndex].reps = reps
        snapshot.exercises[exerciseIndex].sets[setIndex].type = type
        snapshot.exercises[exerciseIndex].sets[setIndex].isCompleted = true
        let now = Date()
        snapshot.exercises[exerciseIndex].sets[setIndex].completedAt = now
        snapshot.recordEdit(setID: set.id, now: now)
        if exercise.defaultRestSeconds > 0, snapshot.firstIncompletePointer != nil {
            let end = now.addingTimeInterval(TimeInterval(exercise.defaultRestSeconds))
            snapshot.restEndDate = end
            startRestCountdown(until: end)
        } else {
            snapshot.restEndDate = nil
            stopRestCountdown()
        }
        activeSession = snapshot
        WKInterfaceDevice.current().play(.success)
        sendProgress()
    }

    func addSet(exerciseIndex: Int) {
        guard var snapshot = activeSession,
              snapshot.exercises.indices.contains(exerciseIndex) else {
            return
        }
        let exercise = snapshot.exercises[exerciseIndex]
        let last = exercise.sets.last
        let newSet = WatchSetSnapshot(
            id: UUID(),
            order: exercise.sets.count,
            type: last?.type ?? .working,
            weightKg: last?.weightKg,
            reps: last?.reps,
            isCompleted: false
        )
        snapshot.exercises[exerciseIndex].sets.append(newSet)
        snapshot.recordEdit(setID: newSet.id)
        activeSession = snapshot
        sendProgress()
    }

    func skipRest() {
        stopRestCountdown()
        guard var snapshot = activeSession else { return }
        snapshot.restEndDate = nil
        snapshot.recordEdit()
        activeSession = snapshot
        sendProgress()
    }

    func finishWorkout() {
        guard var snapshot = activeSession else { return }
        snapshot.updatedAt = Date()
        snapshot.restEndDate = nil
        let pending = pendingFinishes + [snapshot]
        guard let data = try? JSONEncoder().encode(pending) else {
            syncError = "记录保存失败，请重试。"
            return
        }
        UserDefaults.standard.set(data, forKey: pendingKey)
        pendingFinishes = pending
        rememberFinish(snapshot.sessionId)
        stopRestCountdown()
        stopHKWorkout()
        activeSession = nil
        retrySync()
    }

    func startRestCountdown(until endDate: Date) {
        restTimer?.invalidate()
        restEndDate = endDate
        let initial = Int(ceil(endDate.timeIntervalSinceNow))
        guard initial > 0 else {
            stopRestCountdown()
            return
        }
        restRemainingSeconds = initial
        isResting = true

        restTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self, let target = self.restEndDate else { return }
            let left = Int(ceil(target.timeIntervalSinceNow))
            DispatchQueue.main.async {
                if left <= 0 {
                    self.stopRestCountdown()
                    WKInterfaceDevice.current().play(.notification)
                } else {
                    self.restRemainingSeconds = left
                }
            }
        }
    }

    func stopRestCountdown() {
        restTimer?.invalidate()
        restTimer = nil
        restEndDate = nil
        isResting = false
        restRemainingSeconds = 0
    }

    private func applyEnvelope(_ envelope: WatchContextEnvelope) {
        DispatchQueue.main.async {
            if self.pendingFinishes.contains(where: { envelope.acknowledgesFinish($0.sessionId) }) {
                self.pendingFinishes.removeAll { envelope.acknowledgesFinish($0.sessionId) }
                if let data = try? JSONEncoder().encode(self.pendingFinishes) {
                    UserDefaults.standard.set(data, forKey: self.pendingKey)
                }
            }
            guard envelope.timestamp >= self.envelopeTimestamp else { return }
            self.envelopeTimestamp = envelope.timestamp
            if self.templates != envelope.templates {
                self.templates = envelope.templates
                self.saveCachedTemplates(envelope.templates)
            }
            guard envelope.canReplace(self.activeSession, lastFinishedID: self.lastFinishedID) else { return }
            if var session = envelope.activeSession {
                guard !self.pendingFinishes.contains(where: { $0.sessionId == session.sessionId }) else { return }
                if let current = self.activeSession, current.sessionId != session.sessionId {
                    self.stopHKWorkout()
                }
                session.editID = nil
                session.changedSetIDs = []
                self.activeSession = session
                self.syncError = nil
                self.requestHealthAuthorizationAndStart()
                if let endDate = session.restEndDate, endDate > Date() {
                    self.startRestCountdown(until: endDate)
                } else {
                    self.stopRestCountdown()
                }
            } else if let current = self.activeSession {
                self.rememberFinish(current.sessionId)
                self.activeSession = nil
                self.stopRestCountdown()
                self.stopHKWorkout()
            }
        }
    }

    // MARK: - WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async {
            self.isPhoneReachable = session.isReachable
            if activationState == .activated { self.retrySync() }
        }
        if let envelope = WatchSyncCodec.decodeEnvelope(from: session.receivedApplicationContext) {
            applyEnvelope(envelope)
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isPhoneReachable = session.isReachable
            if session.isReachable { self.retrySync() }
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        if let envelope = WatchSyncCodec.decodeEnvelope(from: message) {
            applyEnvelope(envelope)
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        if let envelope = WatchSyncCodec.decodeEnvelope(from: applicationContext) {
            applyEnvelope(envelope)
        }
    }

    // MARK: - HKWorkoutSessionDelegate & HKLiveWorkoutBuilderDelegate

    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        DispatchQueue.main.async {
            if toState == .stopped {
                self.saveStoppedWorkout(workoutSession, at: date)
            } else if toState == .ended, self.workoutBuilder != nil {
                self.endHealthSession(workoutSession, problem: "健康采集已中断，请核对健康 App 中的训练。")
            }
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        DispatchQueue.main.async {
            self.endHealthSession(workoutSession, problem: "健康采集中断，逐组记录仍保留在 Vigor。")
        }
    }

    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        for type in collectedTypes {
            guard let quantityType = type as? HKQuantityType,
                  let statistics = workoutBuilder.statistics(for: quantityType) else {
                continue
            }

            if quantityType == HKQuantityType.quantityType(forIdentifier: .heartRate) {
                let unit = HKUnit.count().unitDivided(by: .minute())
                let value = statistics.mostRecentQuantity()?.doubleValue(for: unit) ?? 0
                DispatchQueue.main.async {
                    guard self.workoutBuilder === workoutBuilder, !self.stoppingHealthWorkout else { return }
                    self.heartRateBPM = value
                }
            } else if quantityType == HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
                let value = statistics.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
                DispatchQueue.main.async {
                    guard self.workoutBuilder === workoutBuilder, !self.stoppingHealthWorkout else { return }
                    self.activeCalories = value
                }
            }
        }
    }
}
