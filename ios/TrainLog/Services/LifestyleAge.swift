import Foundation

enum LifestyleMetric: String, Codable, CaseIterable, Identifiable {
    case sleep, regularity, steps, lowZone, highZone, strength, oxygen, pulse, waist, fat, habit

    enum Group: String { case rest, movement, cardio, body }

    var id: Self { self }
    var group: Group {
        switch self {
        case .sleep, .regularity: return .rest
        case .steps, .lowZone, .highZone, .strength, .habit: return .movement
        case .oxygen, .pulse: return .cardio
        case .waist, .fat: return .body
        }
    }

    var title: String {
        switch self {
        case .sleep: return "平均睡眠"
        case .regularity: return "入睡时间波动"
        case .steps: return "日均步数"
        case .lowZone: return "Z1–Z3 训练"
        case .highZone: return "Z4–Z5 训练"
        case .strength: return "力量训练"
        case .oxygen: return "最大摄氧量"
        case .pulse: return "静息心率"
        case .waist: return "腰围"
        case .fat: return "体脂率"
        case .habit: return "运动习惯"
        }
    }

    var icon: String {
        switch self {
        case .sleep: return "moon.zzz.fill"
        case .regularity: return "bed.double.fill"
        case .steps: return "shoeprints.fill"
        case .lowZone: return "figure.outdoor.cycle"
        case .highZone: return "figure.run"
        case .strength: return "dumbbell.fill"
        case .oxygen: return "lungs.fill"
        case .pulse: return "heart.fill"
        case .waist: return "ruler"
        case .fat: return "figure.stand"
        case .habit: return "calendar"
        }
    }

    var unit: String {
        switch self {
        case .sleep: return "小时"
        case .regularity: return "分钟"
        case .steps: return "步"
        case .strength, .lowZone, .highZone: return "分钟/周"
        case .oxygen: return "mL/kg/min"
        case .pulse: return "次/分"
        case .waist: return "cm"
        case .fat: return "%"
        case .habit: return "指数"
        }
    }

    var range: ClosedRange<Double> {
        switch self {
        case .sleep: return 0.1...18
        case .regularity: return 0...540
        case .steps: return 0...200_000
        case .lowZone, .highZone, .strength: return 0...10_080
        case .oxygen: return 5...110
        case .pulse: return FitnessCheck.pulseRange
        case .waist: return FitnessCheck.waistRange
        case .fat: return 1...80
        case .habit: return 0...45
        }
    }

    func format(_ value: Double) -> String {
        String(format: self == .steps ? "%.0f" : "%.1f", value)
    }
}

struct LifestyleReading: Codable, Equatable {
    enum Source: String, Codable {
        case manual, health, vigor, combined, recordedZones, estimatedZones, mixedZones
        var label: String {
            switch self {
            case .manual: return "手填"
            case .health: return "苹果健康"
            case .vigor: return "Vigor"
            case .combined: return "苹果健康与 Vigor"
            case .recordedZones: return "苹果健康 · 系统分区"
            case .estimatedZones: return "苹果健康 · 估算分区"
            case .mixedZones: return "苹果健康 · 系统分区和估算"
            }
        }
    }
    let value: Double
    let source: Source
    let date: LocalDay
    var days: Int = 0

    func origin(on day: LocalDay) -> String {
        let when = date == day ? "" : " · \(date.shortLabel)"
        let period = days == 0 ? "" : " · \(days) 天"
        return source.label + period + when
    }

    func valid(for metric: LifestyleMetric, on day: LocalDay) -> Bool {
        date.date != nil && date <= day && (0...7).contains(days) && metric.range.contains(value)
        && (metric != .steps || value.rounded() == value)
    }
}

struct FitnessHabit: Equatable, Codable {
    let frequency: ExerciseFrequency
    let halfHour: Bool?
    let effort: ExerciseEffort?

    var valid: Bool {
        frequency == .rarely ? effort == nil && halfHour == nil : effort != nil && halfHour != nil
    }
    var index: Double { frequency.weight * (effort?.weight ?? 0) * (halfHour == true ? 1.5 : 1) }

    var label: String {
        guard let effort, let halfHour else { return "每周不到 1 次" }
        return "每周\(frequency.label) · \(halfHour ? "至少 30 分钟" : "不足 30 分钟") · \(effort.label)"
    }
}

struct LifestyleEffect: Identifiable, Equatable {
    let metric: LifestyleMetric
    let tenths: Int
    let rule: String
    var id: LifestyleMetric { metric }

    var label: String {
        tenths == 0 ? "0.0 岁" : String(format: "%+.1f 岁", Double(tenths) / 10)
    }
}

struct LifestyleCheck: Identifiable, Codable, Equatable {
    let day: LocalDay
    let age: Int
    let sex: BiologicalSex
    let heightCm: Double
    let readings: [LifestyleMetric: LifestyleReading]
    let habit: FitnessHabit?
    private(set) var method = 1
    var id: LocalDay { day }

    var usesHabit: Bool {
        habit != nil && readings[.strength] == nil && readings[.lowZone] == nil && readings[.highZone] == nil
    }

    var metrics: [LifestyleMetric] {
        LifestyleMetric.allCases.filter { $0 == .habit ? usesHabit : readings[$0] != nil }
    }

    var hasCoverage: Bool {
        metrics.count >= 3 && Set(metrics.map(\.group)).count >= 2
    }

    var valid: Bool {
        guard method == 1, day.date != nil, FitnessCheck.ages.contains(age),
              (130...220).contains(heightCm), readings[.habit] == nil, habit?.valid != false,
              readings.allSatisfy({ $0.value.valid(for: $0.key, on: day) }), hasCoverage else { return false }
        let minutes = [LifestyleMetric.lowZone, .highZone, .strength].compactMap { readings[$0]?.value }
        return minutes.reduce(0, +) <= 10_080
    }

    var heartCheck: FitnessCheck? {
        guard let waist = readings[.waist], let pulse = readings[.pulse], let habit else { return nil }
        let item = FitnessCheck(
            day: day, age: age, sex: sex, waist: waist.value, pulse: pulse.value,
            pulseDays: pulse.days, frequency: habit.frequency, effort: habit.effort, halfHour: habit.halfHour
        )
        return item.estimate == nil ? nil : item
    }

    var referenceOxygen: Double { FitnessAge.referenceOxygen(age: age, sex: sex) }

    var effects: [LifestyleEffect] {
        metrics.compactMap { metric in
            guard let x = metric == .habit ? habit?.index : readings[metric]?.value else { return nil }
            return effect(metric, x)
        }
    }

    var delta: Int { effects.reduce(0) { $0 + $1.tenths } }
    var years: Double { Double(age * 10 + delta) / 10 }
    var label: String { String(format: "%.1f 岁", years) }

    private func effect(_ metric: LifestyleMetric, _ x: Double) -> LifestyleEffect {
        func bounded(_ adjustment: Double, limit: Double, rule: String) -> LifestyleEffect {
            let scaled = min(limit, max(-limit, adjustment)) * 10
            let tenths = Int(((scaled * 1_000_000).rounded() / 1_000_000).rounded())
            return LifestyleEffect(metric: metric, tenths: tenths, rule: rule)
        }
        func distance(_ lower: Double, _ upper: Double) -> Double {
            max(0, lower - x, x - upper)
        }

        switch metric {
        case .sleep:
            return bounded(-0.6 + 0.6 * distance(7, 9), limit: 0.6,
                           rule: "7–9 小时记 −0.6 岁。每偏离 1 小时加 0.6，最多 +0.6。按醒来日汇总近 7 晚。")
        case .regularity:
            return bounded((x - 60) / 90, limit: 0.5,
                           rule: "最近 7 晚入睡时刻的标准差，至少需要 3 晚。以 60 分钟为零点，每多 9 分钟加 0.1 岁，反向同理，上下限 ±0.5。")
        case .steps:
            return bounded((7000 - x) / 5000 * 0.6, limit: 0.6,
                           rule: "以日均 7,000 步为零点，每多 5,000 步减 0.6 岁，反向同理，上下限 ±0.6。只统计有记录的日期。")
        case .lowZone:
            return bounded(-x / 150 * 0.5, limit: 0.5,
                           rule: "每周 150 分钟及以上记 −0.5 岁，少于时按比例折算。仅参考已有训练心率覆盖的非力量时段。")
        case .highZone:
            return bounded(-x / 75 * 0.3, limit: 0.3,
                           rule: "每周 75 分钟及以上记 −0.3 岁，少于时按比例折算。没有高强度训练也不加岁，不需要为数字增加强度。")
        case .strength:
            return bounded((45 - x) / 90, limit: 0.5,
                           rule: "每周 45 分钟为零点，每多 9 分钟减 0.1 岁，反向同理，上下限 ±0.5。分钟数包含组间休息。")
        case .oxygen:
            let ref = String(format: "%.1f", referenceOxygen)
            return bounded((referenceOxygen - x) / 10, limit: 1,
                           rule: "与档案年龄组参考均值 \(ref) mL/kg/min 比较。每高 1 个单位减 0.1 岁，反向同理，上下限 ±1.0。手表估算和实验室测量有差异。")
        case .pulse:
            return bounded((max(60, x) - 70) / 20, limit: 0.5,
                           rule: "以 70 次/分为零点，每高 2 次加 0.1 岁，反向同理，上下限 ±0.5。低于 60 不再减分，不能用来判断心率是否正常。")
        case .waist:
            let ratio = x / heightCm
            let rendered = String(format: "%.2f", ratio)
            return bounded((max(0.4, ratio) - 0.5) * 4, limit: 0.4,
                           rule: "腰围除以档案身高为 \(rendered)。以 0.50 为零点，比例每高 0.10 加 0.4 岁，反向同理，上下限 ±0.4。")
        case .fat:
            let band = age < 40 ? 0 : (age < 60 ? 1 : 2)
            let ranges = sex == .male ? [(8, 20), (11, 22), (13, 25)] : [(21, 33), (23, 34), (24, 36)]
            let (low, high) = ranges[band]
            return bounded(-0.2 + 0.1 * distance(Double(low), Double(high)), limit: 0.4,
                           rule: "按档案分组，\(low)%–\(high)% 记 −0.2 岁，向任一侧每偏离 1 个百分点加 0.1，最多 +0.4。家用体脂测量可能波动。")
        case .habit:
            return bounded((10 - x) * 0.03, limit: 0.6,
                           rule: "未提供分区或力量时长，改用运动问卷。指数 10 为零点，每高 10 减 0.3 岁，反向同理，上下限 ±0.6。提供训练分钟后停止叠加。")
        }
    }
}

struct LifestyleWeek: Identifiable {
    let start: Date
    let records: [LifestyleCheck]
    var id: Date { start }
    var mean: Double? {
        guard !records.isEmpty else { return nil }
        return records.reduce(0.0) { $0 + $1.years } / Double(records.count)
    }

    static func recent(_ records: [LifestyleCheck], through end: Date, calendar: Calendar = .current) -> [Self] {
        var iso = Calendar(identifier: .iso8601)
        iso.timeZone = calendar.timeZone
        guard let start = iso.dateInterval(of: .weekOfYear, for: end)?.start else { return [] }
        return (-7...0).compactMap { offset in
            guard let monday = iso.date(byAdding: .day, value: offset * 7, to: start),
                  let next = iso.date(byAdding: .day, value: 7, to: monday) else { return nil }
            let from = LocalDay(monday, calendar: iso)
            let until = LocalDay(next, calendar: iso)
            let today = LocalDay(end, calendar: iso)
            return LifestyleWeek(start: monday, records: records.filter { $0.day >= from && $0.day < until && $0.day <= today })
        }
    }
}
