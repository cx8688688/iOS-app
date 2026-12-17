import Foundation

enum ExerciseFrequency: String, Codable, CaseIterable {
    case rarely, once, several, mostDays
    var label: String {
        switch self {
        case .rarely: return "不到 1 次"
        case .once: return "1 次"
        case .several: return "2–3 次"
        case .mostDays: return "几乎每天"
        }
    }
    var weight: Double {
        switch self {
        case .rarely: return 0
        case .once: return 1
        case .several: return 2
        case .mostDays: return 3
        }
    }
}

enum ExerciseEffort: String, Codable, CaseIterable {
    case light, moderate, vigorous
    var label: String {
        switch self {
        case .light: return "轻松不喘"
        case .moderate: return "气喘出汗"
        case .vigorous: return "接近力竭"
        }
    }
    var weight: Double {
        switch self {
        case .light: return 0
        case .moderate: return 5
        case .vigorous: return 10
        }
    }
}

struct FitnessCheck: Identifiable, Codable, Equatable {
    let day: LocalDay
    let age: Int
    let sex: BiologicalSex
    let waist: Double
    let pulse: Double
    let pulseDays: Int
    let frequency: ExerciseFrequency
    let effort: ExerciseEffort?
    let halfHour: Bool?
    var id: LocalDay { day }

    static let ages = 20...79
    static let waistRange = 40.0...200.0
    static let pulseRange = 30.0...150.0

    var isValid: Bool {
        Self.ages.contains(age) && Self.waistRange.contains(waist) && Self.pulseRange.contains(pulse)
        && (0...7).contains(pulseDays)
        && (frequency == .rarely ? effort == nil && halfHour == nil : effort != nil && halfHour != nil)
    }

    var habit: FitnessHabit { FitnessHabit(frequency: frequency, halfHour: halfHour, effort: effort) }
    var activityIndex: Double { habit.index }
    var activityLabel: String { habit.label }

    var estimate: FitnessAge? {
        guard isValid else { return nil }
        let peak: Double
        switch sex {
        case .male:
            peak = 100.27 - 0.296 * Double(age) - 0.369 * waist - 0.155 * pulse + 0.226 * activityIndex
        case .female:
            peak = 74.74 - 0.247 * Double(age) - 0.259 * waist - 0.114 * pulse + 0.198 * activityIndex
        }
        return FitnessAge(peak: peak, sex: sex)
    }
}

struct FitnessAge: Equatable {
    enum Boundary { case younger, older }
    let peak: Double
    let years: Int
    let boundary: Boundary?

    var label: String {
        switch boundary {
        case .younger: return "≤25 岁"
        case .older: return "≥75 岁"
        case nil: return "约 \(years) 岁"
        }
    }

    private static func values(for sex: BiologicalSex) -> [Double] {
        sex == .male
            ? [54.4, 49.1, 47.2, 42.6, 39.2, 35.3]
            : [43.0, 40.0, 38.4, 34.4, 31.1, 28.3]
    }

    static func referenceOxygen(age: Int, sex: BiologicalSex) -> Double {
        values(for: sex)[max(0, min(5, age / 10 - 2))]
    }

    init?(peak: Double, sex: BiologicalSex) {
        guard peak.isFinite, peak > 0 else { return nil }
        self.peak = peak
        let reference = Self.values(for: sex)
        if peak > reference[0] {
            years = 25
            boundary = .younger
        } else if let upper = (1..<reference.count).first(where: { peak >= reference[$0] }) {
            let start = reference[upper - 1]
            let fraction = (start - peak) / (start - reference[upper])
            years = 25 + (upper - 1) * 10 + Int((fraction * 10).rounded())
            boundary = nil
        } else {
            years = 75
            boundary = .older
        }
    }
}

struct FitnessDraft: Equatable {
    private(set) var inputs = [LifestyleMetric: String]()
    private(set) var sources = [LifestyleMetric: LifestyleReading]()
    private var edited = Set<LifestyleMetric>()
    var frequency: ExerciseFrequency?
    var effort: ExerciseEffort?
    var halfHour: Bool?

    init(previous: FitnessCheck? = nil, today: LocalDay, last: LifestyleCheck? = nil) {
        if let last, last.day <= today {
            apply(last.readings, on: today)
            frequency = last.habit?.frequency
            effort = last.habit?.effort
            halfHour = last.habit?.halfHour
        } else if let previous, previous.day <= today {
            apply([
                .waist: LifestyleReading(value: previous.waist, source: .manual, date: previous.day),
                .pulse: LifestyleReading(
                    value: previous.pulse, source: previous.pulseDays > 0 ? .health : .manual,
                    date: previous.day, days: previous.pulseDays
                )
            ], on: today)
            frequency = previous.frequency
            effort = previous.effort
            halfHour = previous.halfHour
        }
    }

    mutating func apply(_ values: [LifestyleMetric: LifestyleReading], on day: LocalDay) {
        for (metric, reading) in values where metric != .habit && !edited.contains(metric) {
            guard reading.valid(for: metric, on: day) else { continue }
            if let source = sources[metric], source.date > reading.date ||
                (source.date == day && source.source == .manual) { continue }
            inputs[metric] = metric.format(reading.value)
            sources[metric] = reading
        }
    }

    subscript(_ metric: LifestyleMetric) -> String {
        get { inputs[metric] ?? "" }
        set {
            edited.insert(metric)
            inputs[metric] = newValue
            sources[metric] = nil
        }
    }

    mutating func retainEdits(from draft: Self, original: Self) {
        for metric in draft.edited { self[metric] = draft[metric] }
        if draft.frequency != original.frequency || draft.halfHour != original.halfHour || draft.effort != original.effort {
            frequency = draft.frequency
            halfHour = draft.halfHour
            effort = draft.effort
        }
    }

    private static func number(_ input: String) -> Double? {
        let normalized = input.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: "，", with: ".")
        guard !normalized.isEmpty, normalized.allSatisfy({ "0123456789.".contains($0) }),
              let value = Double(normalized), value.isFinite else { return nil }
        return value
    }

    func invalid(_ metric: LifestyleMetric) -> Bool {
        let text = self[metric].trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return false }
        guard let x = Self.number(text), metric.range.contains(x) else { return true }
        return metric == .steps && x.rounded() != x
    }

    var habit: FitnessHabit? {
        guard let frequency else { return nil }
        let entry = FitnessHabit(frequency: frequency, halfHour: frequency == .rarely ? nil : halfHour,
                                 effort: frequency == .rarely ? nil : effort)
        return entry.valid ? entry : nil
    }

    func snapshot(profile: BodyProfile, day: LocalDay) -> LifestyleCheck? {
        guard profile.hasProfile, FitnessCheck.ages.contains(profile.age),
              !inputs.keys.contains(where: invalid), frequency == nil || habit != nil else { return nil }
        var readings: [LifestyleMetric: LifestyleReading] = [:]
        for (metric, string) in inputs {
            guard let value = Self.number(string) else { continue }
            readings[metric] = sources[metric] ?? LifestyleReading(
                value: LifestyleSummary.rounded(value), source: .manual, date: day
            )
        }
        return LifestyleCheck(
            day: day, age: profile.age, sex: profile.sex, heightCm: profile.heightCm,
            readings: readings, habit: habit
        )
    }
}
