import Foundation

struct Day: Codable, Hashable, Comparable, Identifiable {
    let year: Int
    let month: Int
    let day: Int

    var id: Self { self }
    static var minimum: Day { Day(Date(timeIntervalSince1970: 43_200)) }

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        calendar.firstWeekday = 2
        return calendar
    }

    init(_ date: Date = Date(), calendar: Calendar = Day.calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        year = parts.year ?? 0
        month = parts.month ?? 0
        day = parts.day ?? 0
    }

    var date: Date {
        Day.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? .distantPast
    }

    var valid: Bool {
        (1900...9999).contains(year) && (1...12).contains(month) && (1...31).contains(day) && Day(date) == self
    }

    static func < (lhs: Day, rhs: Day) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    func adding(_ days: Int) -> Day {
        Day(Self.calendar.date(byAdding: .day, value: days, to: date) ?? date)
    }

    func distance(to other: Day) -> Int {
        Day.calendar.dateComponents([.day], from: date, to: other.date).day ?? 0
    }

    var weekday: Int { (Self.calendar.component(.weekday, from: date) + 5) % 7 }
    static let weekdayNames = ["一","二","三","四","五","六","日"]
    var weekdayName: String { Self.weekdayNames[weekday] }
    var label: String { "\(month)月\(day)日" }
    var fullLabel: String { "\(year)年\(label) 周\(weekdayName)" }
    var iso: String { String(format: "%04d-%02d-%02d", year, month, day) }
    func trailing(_ count: Int) -> [Day] {
        guard count > 0 else { return [] }
        return (1...count).map { adding($0 - count) }
    }
}

struct InputError: LocalizedError, Equatable {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    var decimal: Double? {
        let raw = trimmed.replacingOccurrences(of: ",", with: ".")
        guard !raw.isEmpty, raw.count <= 12,
              raw.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }),
              let value = Double(raw), value.isFinite else { return nil }
        return value
    }
}

extension Double {
    var oneDecimal: String { String(format: "%.1f", self) }
    var compact: String {
        if rounded() == self { return String(format: "%.0f", self) }
        return String(format: "%.2f", self).replacingOccurrences(of: #"0$"#, with: "", options: .regularExpression)
    }
}
