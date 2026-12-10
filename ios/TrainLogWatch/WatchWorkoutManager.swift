import Foundation
import HealthKit
import WatchConnectivity
import WatchKit

final class WatchWorkoutManager: NSObject, ObservableObject, WCSessionDelegate, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    @Published var activeSession: WatchSessionSnapshot?
    @Published var templates: [WatchTemplateSummary] = []
    @Published var heartRateBPM: Double = 0
    @Published var activeCalories: Double = 0
    @Published var isPhoneReachable = false
    @Published var restRemainingSeconds: Int = 0
    @Published var isResting = false

    private let healthStore = HKHealthStore()
    private var workoutSession: HKWorkoutSession?
    private var workoutBuilder: HKLiveWorkoutBuilder?
    private var restTimer: Timer?
    private var restEndDate: Date?
    private let cachedTemplatesKey = "trainlog.watch.cachedTemplates.v1"

    override init() {
        super.init()
        loadCachedTemplates()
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
        guard HKHealthStore.isHealthDataAvailable() else { return }
        var readTypes: Set<HKObjectType> = []
        if let hr = HKQuantityType.quantityType(forIdentifier: .heartRate) {
            readTypes.insert(hr)
        }
        if let energy = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
            readTypes.insert(energy)
        }
        let shareTypes: Set<HKSampleType> = [HKObjectType.workoutType()]

        healthStore.requestAuthorization(toShare: shareTypes, read: readTypes) { [weak self] success, _ in
            guard success else { return }
            DispatchQueue.main.async {
                self?.startHKWorkoutIfNeeded()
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
            builder.beginCollection(withStart: now) { _, _ in }
        } catch {
            workoutSession = nil
            workoutBuilder = nil
        }
    }

    private func stopHKWorkout() {
        guard let session = workoutSession, let builder = workoutBuilder else { return }
        let now = Date()
        session.end()
        builder.endCollection(withEnd: now) { _, _ in
            builder.finishWorkout { _, _ in }
        }
        workoutSession = nil
        workoutBuilder = nil
        DispatchQueue.main.async {
            self.heartRateBPM = 0
            self.activeCalories = 0
        }
    }

    func sendCommand(_ command: WatchActionCommand) {
        guard WCSession.isSupported() else { return }
        let wc = WCSession.default
        guard wc.activationState == .activated,
              let payload = try? WatchSyncCodec.encodeCommand(command) else { return }

        if wc.isReachable {
            wc.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        } else {
            try? wc.updateApplicationContext(payload)
        }
    }

    func startTemplate(_ template: WatchTemplateSummary) {
        if !template.exercises.isEmpty {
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
            activeSession = WatchSessionSnapshot(
                sessionId: UUID(),
                title: template.name,
                startedAt: Date(),
                exercises: localExercises,
                restEndDate: nil,
                updatedAt: Date()
            )
        }
        if isPhoneReachable {
            sendCommand(.startTemplate(templateId: template.id))
        }
        requestHealthAuthorizationAndStart()
    }

    func completeSet(exerciseIndex: Int, setIndex: Int, weightKg: Double?, reps: Int?, type: WatchSetType) {
        guard var snapshot = activeSession,
              exerciseIndex < snapshot.exercises.count,
              setIndex < snapshot.exercises[exerciseIndex].sets.count else {
            return
        }

        let exercise = snapshot.exercises[exerciseIndex]
        let set = exercise.sets[setIndex]

        snapshot.exercises[exerciseIndex].sets[setIndex].weightKg = weightKg
        snapshot.exercises[exerciseIndex].sets[setIndex].reps = reps
        snapshot.exercises[exerciseIndex].sets[setIndex].type = type
        snapshot.exercises[exerciseIndex].sets[setIndex].isCompleted = true
        snapshot.updatedAt = Date()
        activeSession = snapshot

        WKInterfaceDevice.current().play(.success)

        sendCommand(.completeSet(
            sessionId: snapshot.sessionId,
            exerciseId: exercise.id,
            setId: set.id,
            weightKg: weightKg,
            reps: reps,
            type: type
        ))

        if exercise.defaultRestSeconds > 0, snapshot.firstIncompletePointer != nil {
            startRestCountdown(until: Date().addingTimeInterval(TimeInterval(exercise.defaultRestSeconds)))
        } else {
            stopRestCountdown()
        }
    }

    func addSet(exerciseIndex: Int) {
        guard var snapshot = activeSession,
              exerciseIndex < snapshot.exercises.count else {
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
        snapshot.updatedAt = Date()
        activeSession = snapshot

        sendCommand(.addSet(sessionId: snapshot.sessionId, exerciseId: exercise.id))
    }

    func finishWorkout() {
        if var snapshot = activeSession {
            snapshot.updatedAt = Date()
            if WCSession.isSupported(), WCSession.default.activationState == .activated {
                if let payload = try? WatchSyncCodec.encodeCommand(.syncCompletedSession(snapshot)) {
                    WCSession.default.transferUserInfo(payload)
                }
            }
            sendCommand(.finishSession(sessionId: snapshot.sessionId))
        }
        stopRestCountdown()
        stopHKWorkout()
        activeSession = nil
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
            if !envelope.templates.isEmpty {
                self.templates = envelope.templates
                self.saveCachedTemplates(envelope.templates)
            }
            if let session = envelope.activeSession {
                self.activeSession = session
                self.requestHealthAuthorizationAndStart()
                if let endDate = session.restEndDate, endDate > Date() {
                    self.startRestCountdown(until: endDate)
                }
            } else if self.isPhoneReachable {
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
        }
        if let envelope = WatchSyncCodec.decodeEnvelope(from: session.receivedApplicationContext) {
            applyEnvelope(envelope)
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isPhoneReachable = session.isReachable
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

    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {}

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {}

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
                    self.heartRateBPM = value
                }
            } else if quantityType == HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
                let value = statistics.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
                DispatchQueue.main.async {
                    self.activeCalories = value
                }
            }
        }
    }
}
