import Foundation
import SwiftData

enum Weekday: Int, Codable, CaseIterable, Identifiable {
    case monday = 1
    case tuesday = 2
    case wednesday = 3
    case thursday = 4
    case friday = 5
    case saturday = 6
    case sunday = 7

    var id: Int { rawValue }

    var shortLabel: String {
        switch self {
        case .monday: return "一"
        case .tuesday: return "二"
        case .wednesday: return "三"
        case .thursday: return "四"
        case .friday: return "五"
        case .saturday: return "六"
        case .sunday: return "日"
        }
    }

    var fullLabel: String {
        "周\(shortLabel)"
    }

    static func from(date: Date, calendar: Calendar = .current) -> Weekday {
        fromCalendarWeekday(calendar.component(.weekday, from: date))
    }

    static func fromCalendarWeekday(_ systemWeekday: Int) -> Weekday {
        switch systemWeekday {
        case 2: return .monday
        case 3: return .tuesday
        case 4: return .wednesday
        case 5: return .thursday
        case 6: return .friday
        case 7: return .saturday
        default: return .sunday
        }
    }
}

@Model
final class WeeklyPlan {
    var id: UUID
    var name: String
    var goalSummary: String
    var sourceText: String?
    var dietAdvice: String?
    var createdAt: Date
    var updatedAt: Date

    @Relationship(deleteRule: .cascade, inverse: \WeeklyPlanItem.plan)
    var days: [WeeklyPlanItem]

    init(
        id: UUID = UUID(),
        name: String,
        goalSummary: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        days: [WeeklyPlanItem] = []
    ) {
        self.id = id
        self.name = name
        self.goalSummary = goalSummary
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.days = days
    }

    var sortedDays: [WeeklyPlanItem] {
        days.sorted { $0.weekdayRaw < $1.weekdayRaw }
    }

    func item(for weekday: Weekday) -> WeeklyPlanItem? {
        days.first { $0.weekdayRaw == weekday.rawValue }
    }
}

@Model
final class WeeklyPlanItem {
    var id: UUID
    var weekdayRaw: Int
    var label: String
    var templateId: UUID?
    var isRestDay: Bool

    var plan: WeeklyPlan?

    init(
        id: UUID = UUID(),
        weekday: Weekday,
        label: String,
        templateId: UUID? = nil,
        isRestDay: Bool = false
    ) {
        self.id = id
        self.weekdayRaw = weekday.rawValue
        self.label = label
        self.templateId = templateId
        self.isRestDay = isRestDay
    }

    var weekday: Weekday {
        get { Weekday(rawValue: weekdayRaw) ?? .monday }
        set { weekdayRaw = newValue.rawValue }
    }
}
