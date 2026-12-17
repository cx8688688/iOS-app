import Foundation
import HealthKit

@MainActor
final class HealthKitService: ObservableObject {
    private static let requestKey = "trainlog.health.didRequest.v1"
    private static let lifestyleKey = "trainlog.health.lifestyleRequested.v1"
    @Published private(set) var hasRequestedLifestyle = UserDefaults.standard.bool(forKey: HealthKitService.lifestyleKey)
    private let healthStore = HKHealthStore()
    private var refreshID = UUID()
    private var metricsDay: Date?

    let isAvailable = HKHealthStore.isHealthDataAvailable()
    @Published private(set) var hasRequestedAccess = UserDefaults.standard.bool(forKey: HealthKitService.requestKey)
    @Published private(set) var isRefreshing = false
    @Published private(set) var lastRefresh: Date?
    @Published private(set) var statusMessage: String?
    @Published private var metrics = HealthSnapshot()

    var snapshot: HealthSnapshot {
        guard metricsDay == Calendar.current.startOfDay(for: Date()) else { return HealthSnapshot() }
        return metrics
    }

    var todayActiveBurnKcal: Double? { snapshot.todayActiveBurnKcal }

    var canWriteDietaryEnergy: Bool {
        guard isAvailable, let type = HKQuantityType.quantityType(forIdentifier: .dietaryEnergyConsumed) else {
            return false
        }
        return healthStore.authorizationStatus(for: type) == .sharingAuthorized
    }

    func connectOrRefresh() async {
        guard isAvailable else {
            statusMessage = "当前设备不支持苹果健康。"
            return
        }
        guard !isRefreshing else { return }
        if !hasRequestedAccess {
            var reads = Set<HKObjectType>()
            for identifier in [HKQuantityTypeIdentifier.activeEnergyBurned, .restingHeartRate, .bodyMass] {
                if let type = HKQuantityType.quantityType(forIdentifier: identifier) { reads.insert(type) }
            }
            if let sleep = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) { reads.insert(sleep) }
            var writes = Set<HKSampleType>()
            if let energy = HKQuantityType.quantityType(forIdentifier: .dietaryEnergyConsumed) { writes.insert(energy) }
            do {
                isRefreshing = true
                try await healthStore.requestAuthorization(toShare: writes, read: reads)
                hasRequestedAccess = true
                UserDefaults.standard.set(true, forKey: Self.requestKey)
                isRefreshing = false
            } catch {
                isRefreshing = false
                statusMessage = "权限请求未完成，请稍后再试。"
                return
            }
        }
        await refreshAllMetrics(for: Date())
    }

    func refreshAllMetrics(for date: Date) async {
        guard isAvailable, hasRequestedAccess, Calendar.current.isDateInToday(date) else { return }
        let id = UUID()
        let day = Calendar.current.startOfDay(for: date)
        refreshID = id
        isRefreshing = true
        defer { if id == refreshID { isRefreshing = false } }

        async let activity = activeBurn(for: date)
        async let history = previousWeek(.activeEnergyBurned, unit: .kilocalorie(), asOf: date)
        async let sleep = sleepHistory(through: date, count: 1)
        async let heart = latest(.restingHeartRate, unit: .count().unitDivided(by: .minute()),
                                 since: day, until: date)
        async let restingHistory = previousWeek(.restingHeartRate, unit: .count().unitDivided(by: .minute()), asOf: date)
        async let weight = latest(.bodyMass, unit: .gramUnit(with: .kilo),
                                  since: Calendar.current.date(byAdding: .day, value: -30, to: date), until: date)
        let (burn, previous, hours, pulse, priorHeart, mass) = await (activity, history, sleep, heart, restingHistory, weight)
        guard id == refreshID, !Task.isCancelled, day == Calendar.current.startOfDay(for: Date()) else { return }
        metricsDay = day
        metrics = HealthSnapshot(
            todayActiveBurnKcal: burn, lastNightSleepHours: hours[day],
            restingHeartRateBPM: pulse?.value, latestWeightKg: mass?.value, weightDate: mass?.date,
            previousDays: HealthSummary.previousDays(before: date, activity: previous, restingHeart: priorHeart)
        )
        lastRefresh = date
        statusMessage = metrics.hasData
            ? "已刷新可读数据。缺项可在健康 App 中检查记录与权限。"
            : "未读取到健康数据，可能暂无记录或未开放读取权限。"
    }

    func activeBurn(for date: Date) async -> Double? {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: date)
        guard isAvailable, hasRequestedAccess, start <= Date(),
              let type = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned),
              let end = calendar.date(byAdding: .day, value: 1, to: start) else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: min(end, Date()), options: .strictStartDate)
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, result, _ in
                continuation.resume(returning: result?.sumQuantity()?.doubleValue(for: .kilocalorie()))
            }
            healthStore.execute(query)
        }
    }

    private func previousWeek(
        _ identifier: HKQuantityTypeIdentifier, unit: HKUnit, asOf date: Date
    ) async -> [Date: Double] {
        let calendar = Calendar.current
        let end = calendar.startOfDay(for: date)
        guard let start = calendar.date(byAdding: .day, value: -7, to: end),
              let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return [:] }
        let cumulative = identifier == .activeEnergyBurned || identifier == .stepCount
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let query = HKStatisticsCollectionQuery(
            quantityType: type, quantitySamplePredicate: predicate,
            options: cumulative ? .cumulativeSum : .discreteAverage, anchorDate: start,
            intervalComponents: DateComponents(day: 1)
        )
        return await withCheckedContinuation { continuation in
            query.initialResultsHandler = { _, result, _ in
                var values: [Date: Double] = [:]
                result?.enumerateStatistics(from: start, to: end.addingTimeInterval(-1)) { row, _ in
                    let quantity = cumulative ? row.sumQuantity() : row.averageQuantity()
                    if let quantity {
                        values[calendar.startOfDay(for: row.startDate)] = quantity.doubleValue(for: unit)
                    }
                }
                continuation.resume(returning: values)
            }
            healthStore.execute(query)
        }
    }

    func sleepHistory(through date: Date, count: Int) async -> [Date: Double] {
        guard hasRequestedAccess || hasRequestedLifestyle else { return [:] }
        return await sleepNights(through: date, count: count).mapValues(\.hours)
    }

    private func sleepNights(through date: Date, count: Int) async -> [Date: LifestyleSummary.Night] {
        guard isAvailable, (1...28).contains(count),
              let type = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) else { return [:] }
        let windows = HealthSummary.sleepWindows(through: date, count: count)
        guard let first = windows.first, let last = windows.last else { return [:] }
        let predicate = HKQuery.predicateForSamples(withStart: first.window.start, end: last.window.end, options: [])
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
                let asleep: Set<Int> = [
                    HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
                    HKCategoryValueSleepAnalysis.asleepCore.rawValue,
                    HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
                    HKCategoryValueSleepAnalysis.asleepREM.rawValue
                ]
                let intervals = (samples as? [HKCategorySample] ?? []).compactMap { sample -> DateInterval? in
                    guard asleep.contains(sample.value), sample.endDate > sample.startDate else { return nil }
                    return DateInterval(start: sample.startDate, end: sample.endDate)
                }
                continuation.resume(returning: LifestyleSummary.nights(intervals: intervals, through: date, count: count))
            }
            healthStore.execute(query)
        }
    }

    private func latest(
        _ identifier: HKQuantityTypeIdentifier, unit: HKUnit, since: Date?, until: Date
    ) async -> (value: Double, date: Date)? {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: since, end: until, options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                let item = samples?.first as? HKQuantitySample
                continuation.resume(returning: item.map { ($0.quantity.doubleValue(for: unit), $0.endDate) })
            }
            healthStore.execute(query)
        }
    }

    func saveDietaryEnergy(mealID: UUID, kcal: Double, date: Date) async throws {
        guard canWriteDietaryEnergy, kcal.isFinite, kcal > 0,
              let type = HKQuantityType.quantityType(forIdentifier: .dietaryEnergyConsumed) else { return }
        let quantity = HKQuantity(unit: .kilocalorie(), doubleValue: kcal)
        let sample = HKQuantitySample(
            type: type, quantity: quantity, start: date, end: date,
            metadata: [HKMetadataKeySyncIdentifier: "com.chenghao.trainlog.meal.\(mealID.uuidString)",
                       HKMetadataKeySyncVersion: 1]
        )
        try await healthStore.save(sample)
    }
}

extension HealthKitService {
    func requestLifestyleRead() async throws {
        guard isAvailable else { return }
        var reads: Set<HKObjectType> = [HKObjectType.workoutType()]
        for id in [HKQuantityTypeIdentifier.stepCount, .waistCircumference, .bodyFatPercentage,
                   .vo2Max, .heartRate, .restingHeartRate] {
            if let type = HKQuantityType.quantityType(forIdentifier: id) { reads.insert(type) }
        }
        if let sleep = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) { reads.insert(sleep) }
        try await healthStore.requestAuthorization(toShare: [], read: reads)
        hasRequestedLifestyle = true
        UserDefaults.standard.set(true, forKey: Self.lifestyleKey)
    }

    func lifestyleReadings(
        asOf date: Date, age: Int, localStrength: [DateInterval]
    ) async -> [LifestyleMetric: LifestyleReading] {
        guard let week = LifestyleSummary.week(before: date) else { return [:] }
        let day = LocalDay(date)
        let extended = isAvailable && hasRequestedLifestyle
        var result = [LifestyleMetric: LifestyleReading]()
        if isAvailable && (hasRequestedAccess || extended) {
            async let sleep = sleepNights(through: date, count: 7)
            async let heart = previousWeek(.restingHeartRate, unit: .count().unitDivided(by: .minute()), asOf: date)
            let steps = extended ? await previousWeek(.stepCount, unit: .count(), asOf: date) : [:]
            result = await LifestyleSummary.daily(sleep: sleep, pulse: heart, steps: steps, on: day)
        }
        guard !Task.isCancelled else { return [:] }
        if extended {
            let since = Calendar.current.date(byAdding: .day, value: -90, to: date)
            let oxygen = HKUnit.literUnit(with: .milli).unitDivided(by: .gramUnit(with: .kilo)).unitDivided(by: .minute())
            let fields: [(LifestyleMetric, HKQuantityTypeIdentifier, HKUnit, Double)] = [
                (.waist, .waistCircumference, .meterUnit(with: .centi), 1),
                (.fat, .bodyFatPercentage, .percent(), 100),
                (.oxygen, .vo2Max, oxygen, 1)
            ]
            for (metric, type, unit, scale) in fields {
                guard !Task.isCancelled else { return [:] }
                if let sample = await latest(type, unit: unit, since: since, until: date),
                   sample.date <= date, metric.range.contains(sample.value * scale) {
                    result[metric] = LifestyleReading(
                        value: LifestyleSummary.rounded(sample.value * scale), source: .health, date: LocalDay(sample.date)
                    )
                }
            }
        }
        let workouts = extended ? await workoutDetails(in: week, localStrength: localStrength) : []
        guard !Task.isCancelled else { return [:] }
        let training = LifestyleSummary.training(
            workouts: workouts, localStrength: localStrength, age: age, in: week, on: day
        )
        return result.merging(training) { _, fresh in fresh }
    }

    private func workoutDetails(in week: DateInterval, localStrength: [DateInterval]) async -> [LifestyleSummary.Workout] {
        let range = HKQuery.predicateForSamples(withStart: week.start, end: week.end, options: [])
        let workouts: [HKWorkout] = await lifestyleSamples(HKObjectType.workoutType(), predicate: range)
        var results = [LifestyleSummary.Workout]()
        for workout in workouts where workout.endDate > workout.startDate {
            guard !Task.isCancelled else { return [] }
            let activity = workout.workoutActivityType
            let strength = activity == .traditionalStrengthTraining || activity == .functionalStrengthTraining
            var item = LifestyleSummary.Workout(
                window: DateInterval(start: workout.startDate, end: workout.endDate), strength: strength
            )
            var pausedAt: Date?
            for event in (workout.workoutEvents ?? []).sorted(by: { $0.dateInterval.start < $1.dateInterval.start }) {
                let time = event.dateInterval.start
                switch event.type {
                case .pause, .motionPaused: pausedAt = pausedAt ?? time
                case .resume, .motionResumed:
                    if let start = pausedAt, start < time {
                        item.pauses.append(DateInterval(start: start, end: time))
                    }
                    pausedAt = nil
                default: break
                }
            }
            if let start = pausedAt, start < workout.endDate {
                item.pauses.append(DateInterval(start: start, end: workout.endDate))
            }
            if !strength, let type = HKQuantityType.quantityType(forIdentifier: .heartRate) {
                #if compiler(>=6.4)
                if #available(iOS 27.0, *), let group = workout.zoneGroupsByType?[type] {
                    let overlaps = workouts.contains {
                        $0.uuid != workout.uuid && $0.startDate < workout.endDate && workout.startDate < $0.endDate
                    } || localStrength.contains { $0.start < workout.endDate && workout.startDate < $0.end }
                    item.zoneTimes = LifestyleSummary.recordedZones(
                        group.zoneDurations.sorted { $0.zone.index < $1.zone.index }.map(\.duration),
                        for: item, in: week, overlapping: overlaps
                    )
                    if item.zoneTimes != nil {
                        results.append(item)
                        continue
                    }
                }
                #endif
                let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
                    range, HKQuery.predicateForObjects(from: workout)
                ])
                let samples: [HKQuantitySample] = await lifestyleSamples(type, predicate: predicate)
                let unit = HKUnit.count().unitDivided(by: .minute())
                for sample in samples {
                    guard !Task.isCancelled else { return [] }
                    if sample.count == 1 {
                        item.readings.append(.init(date: sample.startDate, bpm: sample.quantity.doubleValue(for: unit)))
                        continue
                    }
                    let descriptor = HKQuantitySeriesSampleQueryDescriptor(
                        predicate: .quantitySample(type: type, predicate: HKQuery.predicateForObject(with: sample.uuid)),
                        options: .orderByQuantitySampleStartDate
                    )
                    do {
                        for try await entry in descriptor.results(for: healthStore) {
                            guard !Task.isCancelled else { return [] }
                            item.readings.append(.init(
                                date: entry.dateInterval.start, bpm: entry.quantity.doubleValue(for: unit),
                                end: entry.dateInterval.end
                            ))
                        }
                    } catch {
                        continue
                    }
                }
            }
            results.append(item)
        }
        return results
    }

    private func lifestyleSamples<T: HKSample>(_ type: HKSampleType, predicate: NSPredicate) async -> [T] {
        await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil
            ) { _, samples, _ in
                continuation.resume(returning: (samples as? [T]) ?? [])
            }
            healthStore.execute(query)
        }
    }
}
