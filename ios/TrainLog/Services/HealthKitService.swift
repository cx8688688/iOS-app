import Foundation
import HealthKit

@MainActor
final class HealthKitService: ObservableObject {
    @Published private(set) var isAvailable = HKHealthStore.isHealthDataAvailable()
    @Published private(set) var isAuthorized = false
    @Published private(set) var todayActiveBurnKcal: Double?
    @Published private(set) var sevenDayAvgActiveBurnKcal: Double?
    @Published private(set) var lastNightSleepHours: Double?
    @Published private(set) var restingHeartRateBPM: Double?
    @Published private(set) var latestWeightKg: Double?
    @Published private(set) var statusMessage: String?

    private let healthStore = HKHealthStore()

    var snapshot: HealthSnapshot {
        HealthSnapshot(
            todayActiveBurnKcal: todayActiveBurnKcal,
            sevenDayAvgActiveBurnKcal: sevenDayAvgActiveBurnKcal,
            lastNightSleepHours: lastNightSleepHours,
            restingHeartRateBPM: restingHeartRateBPM,
            latestWeightKg: latestWeightKg
        )
    }

    func requestAuthorization() async {
        guard isAvailable else {
            statusMessage = "当前设备不支持苹果健康"
            return
        }

        var readTypes: Set<HKObjectType> = [HKObjectType.workoutType()]
        for id in [HKQuantityTypeIdentifier.activeEnergyBurned, .heartRate, .restingHeartRate, .bodyMass] {
            if let type = HKQuantityType.quantityType(forIdentifier: id) {
                readTypes.insert(type)
            }
        }
        if let sleepType = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) {
            readTypes.insert(sleepType)
        }

        var shareTypes: Set<HKSampleType> = [HKObjectType.workoutType()]
        if let dietaryEnergy = HKQuantityType.quantityType(forIdentifier: .dietaryEnergyConsumed) {
            shareTypes.insert(dietaryEnergy)
        }

        do {
            try await healthStore.requestAuthorization(toShare: shareTypes, read: readTypes)
            isAuthorized = true
            statusMessage = "已连接苹果健康"
            await refreshAllMetrics(for: Date())
        } catch {
            isAuthorized = false
            statusMessage = "未授权苹果健康：\(error.localizedDescription)"
        }
    }

    func refreshAllMetrics(for date: Date) async {
        await refreshActiveBurn(for: date)
        await refreshSevenDayAverageBurn()
        await refreshLastNightSleep()
        await refreshLatestRestingHeartRate()
        await refreshLatestWeight()
    }

    func refreshActiveBurn(for date: Date) async {
        guard isAvailable, isAuthorized,
              let energyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) else {
            return
        }

        let startOfDay = Calendar.current.startOfDay(for: date)
        guard let endOfDay = Calendar.current.date(byAdding: .day, value: 1, to: startOfDay) else { return }
        let predicate = HKQuery.predicateForSamples(withStart: startOfDay, end: endOfDay, options: .strictStartDate)

        todayActiveBurnKcal = await queryCumulativeSum(type: energyType, unit: .kilocalorie(), predicate: predicate)
    }

    private func refreshSevenDayAverageBurn() async {
        guard isAvailable, isAuthorized,
              let energyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) else {
            return
        }
        let end = Date()
        guard let start = Calendar.current.date(byAdding: .day, value: -7, to: end) else { return }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        if let total = await queryCumulativeSum(type: energyType, unit: .kilocalorie(), predicate: predicate), total > 0 {
            sevenDayAvgActiveBurnKcal = (total / 7.0).rounded()
        }
    }

    private func refreshLastNightSleep() async {
        guard isAvailable, isAuthorized,
              let sleepType = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) else {
            return
        }
        let now = Date()
        guard let start = Calendar.current.date(byAdding: .hour, value: -24, to: now) else { return }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: now, options: .strictStartDate)

        let totalSeconds: Double? = await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: sleepType, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
                guard let categorySamples = samples as? [HKCategorySample], !categorySamples.isEmpty else {
                    continuation.resume(returning: nil)
                    return
                }
                let asleepValues: Set<Int> = [
                    HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
                    HKCategoryValueSleepAnalysis.asleepCore.rawValue,
                    HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
                    HKCategoryValueSleepAnalysis.asleepREM.rawValue
                ]
                let seconds = categorySamples
                    .filter { asleepValues.contains($0.value) }
                    .reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
                continuation.resume(returning: seconds > 0 ? seconds : nil)
            }
            healthStore.execute(query)
        }

        if let seconds = totalSeconds {
            lastNightSleepHours = seconds / 3600.0
        }
    }

    private func refreshLatestRestingHeartRate() async {
        guard isAvailable, isAuthorized,
              let rhrType = HKQuantityType.quantityType(forIdentifier: .restingHeartRate) else {
            return
        }
        let unit = HKUnit.count().unitDivided(by: .minute())
        restingHeartRateBPM = await queryLatestSample(type: rhrType, unit: unit)
    }

    private func refreshLatestWeight() async {
        guard isAvailable, isAuthorized,
              let weightType = HKQuantityType.quantityType(forIdentifier: .bodyMass) else {
            return
        }
        latestWeightKg = await queryLatestSample(type: weightType, unit: .gramUnit(with: .kilo))
    }

    func saveDietaryEnergy(kcal: Double, date: Date) async {
        guard isAvailable, isAuthorized, kcal > 0,
              let dietaryType = HKQuantityType.quantityType(forIdentifier: .dietaryEnergyConsumed) else {
            return
        }

        let quantity = HKQuantity(unit: .kilocalorie(), doubleValue: kcal)
        let sample = HKQuantitySample(type: dietaryType, quantity: quantity, start: date, end: date)
        try? await healthStore.save(sample)
    }

    private func queryCumulativeSum(type: HKQuantityType, unit: HKUnit, predicate: NSPredicate) async -> Double? {
        await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, statistics, _ in
                continuation.resume(returning: statistics?.sumQuantity()?.doubleValue(for: unit))
            }
            healthStore.execute(query)
        }
    }

    private func queryLatestSample(type: HKQuantityType, unit: HKUnit) async -> Double? {
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                let value = (samples?.first as? HKQuantitySample)?.quantity.doubleValue(for: unit)
                continuation.resume(returning: value)
            }
            healthStore.execute(query)
        }
    }

    static func effectiveWorkoutBurnKcal(
        healthKitActiveBurn: Double?,
        estimatedSessionBurn: Double
    ) -> (kcal: Double, sourceLabel: String) {
        if let hk = healthKitActiveBurn, hk.isFinite, hk > 0 {
            return (hk.rounded(), "苹果健康")
        }
        return (max(0, estimatedSessionBurn).rounded(), "训练估算")
    }
}
