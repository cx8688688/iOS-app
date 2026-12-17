import Foundation

struct LocalDay: Codable, Hashable, Comparable, Identifiable {
    private let stamp: Int
    var id: Int { stamp }

    init(_ date: Date, calendar: Calendar = .current) {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = calendar.timeZone
        stamp = local.component(.year, from: date) * 10_000
            + local.component(.month, from: date) * 100 + local.component(.day, from: date)
    }

    var date: Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        guard (10_001...99_991_231).contains(stamp),
              let date = calendar.date(from: DateComponents(
                year: stamp / 10_000, month: stamp / 100 % 100, day: stamp % 100, hour: 12
              )), LocalDay(date) == self else { return nil }
        return date
    }

    var label: String { "\(stamp / 10_000)年\(stamp / 100 % 100)月\(stamp % 100)日" }
    var shortLabel: String { "\(stamp / 100 % 100)月\(stamp % 100)日" }
    static func < (lhs: Self, rhs: Self) -> Bool { lhs.stamp < rhs.stamp }
}

enum Feeling: String, CaseIterable, Identifiable {
    case mood = "心情"
    case stress = "压力"
    case energy = "精力"

    var id: String { rawValue }
    var choices: [String] {
        switch self {
        case .mood: return ["低落", "不太好", "一般", "不错", "愉快"]
        case .stress: return ["很小", "较小", "适中", "较大", "很大"]
        case .energy: return ["疲惫", "偏低", "一般", "充足", "充沛"]
        }
    }
}

struct CheckIn: Identifiable, Codable, Equatable {
    let day: LocalDay
    let mood: Int
    let stress: Int
    let energy: Int
    var id: LocalDay { day }

    func value(for feeling: Feeling) -> Int {
        switch feeling {
        case .mood: return mood
        case .stress: return stress
        case .energy: return energy
        }
    }

    var isValid: Bool { [mood, stress, energy].allSatisfy { (1...5).contains($0) } }
}

struct FeelingTrend {
    struct Observation: Identifiable {
        let date: Date
        let checkIn: CheckIn?
        let hours: Double?
        let trained: Bool
        var id: Date { date }
    }

    struct Group {
        let mean: Double?
        let count: Int

        init(_ values: [Double]) {
            let result = HealthSummary.recordedMean(values)
            mean = result.value
            count = result.count
        }
    }

    let days: [Observation]

    init(
        ending today: Date, count: Int, records: [CheckIn], sleep: [Date: Double],
        workouts: [Date], calendar: Calendar = .current
    ) {
        let training = Set(workouts.map { calendar.startOfDay(for: $0) })
        var entries = [LocalDay: CheckIn]()
        for item in records where item.isValid { entries[item.day] = item }
        let end = calendar.startOfDay(for: today)
        days = (0..<max(0, count)).reversed().compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: end) else { return nil }
            return Observation(
                date: date, checkIn: entries[LocalDay(date, calendar: calendar)],
                hours: sleep[date].flatMap { $0.isFinite && $0 > 0 && $0 <= 18 ? $0 : nil },
                trained: training.contains(date)
            )
        }
    }

    func summary(_ feeling: Feeling, matching include: (Observation) -> Bool = { _ in true }) -> Group {
        Group(days.filter(include).compactMap { $0.checkIn.map { Double($0.value(for: feeling)) } })
    }

    var matchedSleep: Group {
        Group(days.compactMap { $0.checkIn == nil ? nil : $0.hours })
    }
}
