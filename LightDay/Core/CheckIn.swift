import Foundation

enum Mood: String, CaseIterable, Codable {
    case veryLow = "很低落"
    case low = "低落"
    case calm = "平静"
    case happy = "愉快"
    case delighted = "很开心"
}

struct MoodEntry: Equatable, Codable {
    let day: Day
    let mood: Mood
}

enum EnergyLevel: String, CaseIterable, Codable {
    case low = "乏力"
    case steady = "一般"
    case high = "充沛"
}

enum Recovery: String, CaseIterable, Codable {
    case tired = "仍疲惫"
    case partial = "有好转"
    case rested = "已恢复"
}

enum CardioAgeGroup: String, CaseIterable, Codable {
    case twenties = "20–29"
    case thirties = "30–39"
    case forties = "40–49"
    case fifties = "50–59"
    case outside = "范围外"

    var label: String { self == .outside ? "不在 20–59 岁内" : rawValue + " 岁" }

    func mean(for sex: Sex) -> Double? {
        switch self {
        case .twenties: return sex == .male ? 42.6 : 37.1
        case .thirties: return sex == .male ? 41.2 : 34.7
        case .forties: return sex == .male ? 38.7 : 32.0
        case .fifties: return sex == .male ? 35.9 : 30.3
        case .outside: return nil
        }
    }
}

struct CardioReading: Equatable, Codable {
    let vo2Max: Double
    let group: CardioAgeGroup
    let sex: Sex?

    static func validValue(_ value: Double) -> Bool {
        (1...100).contains(value) && (value * 100).rounded() / 100 == value
    }

    var valid: Bool {
        Self.validValue(vo2Max) && (group == .outside ? sex == nil : sex != nil)
    }

    enum Match: Equatable {
        case closest(CardioAgeGroup)
        case between(CardioAgeGroup, CardioAgeGroup)
        case above, below, unavailable

        var label: String {
            switch self {
            case .closest(let group): return "接近 \(group.label)组均值"
            case .between(let first, let second): return "与 \(first.label)及 \(second.label)组均值等距"
            case .above: return "高于各组均值"
            case .below: return "低于各组均值"
            case .unavailable: return "超出研究年龄范围"
            }
        }
    }

    var comparison: Match {
        guard valid, let sex else { return .unavailable }
        let points = CardioAgeGroup.allCases.compactMap { group in
            group.mean(for: sex).map { (group, Int(($0 * 100).rounded())) }
        }
        let value = Int((vo2Max * 100).rounded())
        guard let highest = points.first, let lowest = points.last else { return .unavailable }
        if value > highest.1 { return .above }
        if value < lowest.1 { return .below }
        let distances = points.map { ($0.0, abs($0.1 - value)) }
        guard let nearest = distances.min(by: { $0.1 < $1.1 }) else { return .unavailable }
        if let other = distances.first(where: { $0.0 != nearest.0 && $0.1 == nearest.1 }) {
            return .between(nearest.0, other.0)
        }
        return .closest(nearest.0)
    }
}

struct BodyCheck: Equatable, Codable {
    let day: Day
    var energy: EnergyLevel?
    var recovery: Recovery?
    var cardio: CardioReading?

    var valid: Bool {
        day.valid && (energy != nil || recovery != nil || cardio != nil) && (cardio?.valid ?? true)
    }
}
