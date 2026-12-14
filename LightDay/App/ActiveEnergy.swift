import Foundation
import Combine
import HealthKit

@MainActor
final class ActiveEnergy: ObservableObject {
    private let health = HKHealthStore()
    @Published private(set) var enabled = LightDayApp.preferences.bool(forKey: "lightday.activity")
    @Published private(set) var message: String?
    @Published private(set) var busy = false
    @Published private var result: (Day, Double)?
    private var request = UUID()

    func value(on day: Day) -> Double? {
        guard enabled, let result, result.0 == day else { return nil }
        return result.1
    }

    func disconnect() {
        enabled = false
        LightDayApp.preferences.set(false, forKey: "lightday.activity")
        request = UUID()
        result = nil
        message = nil
        busy = false
    }

    func connect(day: Day) async {
        guard !busy, !LightDayApp.isUITest, HKHealthStore.isHealthDataAvailable(),
              let type = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) else {
            message = "当前设备无法读取苹果健康。手动记录和计划仍可使用。"
            return
        }
        busy = true
        do {
            try await health.requestAuthorization(toShare: [], read: [type])
            enabled = true
            LightDayApp.preferences.set(true, forKey: "lightday.activity")
            busy = false
            await refresh(day: day)
        } catch {
            busy = false
            message = "未完成授权，可稍后再试。"
        }
    }

    func refresh(day: Day) async {
        guard enabled else { return }
        let token = UUID()
        request = token
        result = nil
        busy = true
        defer { if token == request { busy = false } }
        let start = Day.calendar.startOfDay(for: day.date)
        let end = min(Day.calendar.startOfDay(for: day.adding(1).date), Date())
        guard start < end, HKHealthStore.isHealthDataAvailable(),
              let type = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) else {
            message = "暂无可用的活动能量。"
            return
        }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let value: Double? = await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, _ in
                continuation.resume(returning: stats?.sumQuantity()?.doubleValue(for: .kilocalorie()))
            }
            health.execute(query)
        }
        guard token == request, !Task.isCancelled, enabled else { return }
        if let value, (0...30_000).contains(value) {
            result = (day, value)
            message = "\(day.label)活动能量 \(Int(value.rounded())) 千卡。"
        } else {
            message = "没有读到这一天的数据。可在健康 App 检查记录和读取权限。"
        }
    }
}
