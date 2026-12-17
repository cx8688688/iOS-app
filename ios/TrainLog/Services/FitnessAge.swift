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

    var activityIndex: Double {
        frequency.weight * (effort?.weight ?? 0) * (halfHour == true ? 1.5 : 1)
    }

    var activityLabel: String {
        guard let effort, let halfHour else { return "每周不到 1 次" }
        return "每周\(frequency.label) · \(halfHour ? "至少 30 分钟" : "不足 30 分钟") · \(effort.label)"
    }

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

    init?(peak: Double, sex: BiologicalSex) {
        guard peak.isFinite, peak > 0 else { return nil }
        self.peak = peak
        let reference = sex == .male
            ? [54.4, 49.1, 47.2, 42.6, 39.2, 35.3]
            : [43.0, 40.0, 38.4, 34.4, 31.1, 28.3]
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
    var waist = ""
    var pulse = ""
    var pulseDays = 0
    var frequency: ExerciseFrequency?
    var effort: ExerciseEffort?
    var halfHour: Bool?

    init(previous: FitnessCheck? = nil, today: LocalDay) {
        guard let previous else { return }
        waist = String(format: "%.1f", previous.waist)
        frequency = previous.frequency
        effort = previous.effort
        halfHour = previous.halfHour
        if previous.day == today {
            pulse = String(format: "%.1f", previous.pulse)
            pulseDays = previous.pulseDays
        }
    }

    static func number(_ input: String) -> Double? {
        let normalized = input.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: "，", with: ".")
        guard !normalized.isEmpty, normalized.allSatisfy({ "0123456789.".contains($0) }),
              let value = Double(normalized), value.isFinite else { return nil }
        return (value * 10).rounded() / 10
    }

    func check(profile: BodyProfile, day: LocalDay) -> FitnessCheck? {
        guard profile.hasProfile, let waist = Self.number(waist), let pulse = Self.number(pulse),
              let frequency else { return nil }
        let record = FitnessCheck(
            day: day, age: profile.age, sex: profile.sex,
            waist: waist, pulse: pulse, pulseDays: pulseDays, frequency: frequency,
            effort: frequency == .rarely ? nil : effort, halfHour: frequency == .rarely ? nil : halfHour
        )
        return record.estimate == nil ? nil : record
    }
}
