import Foundation

enum MealType: String, Codable, CaseIterable, Identifiable {
    case breakfast, lunch, dinner, snack
    var id: Self { self }

    var title: String {
        switch self {
        case .breakfast: return "早餐"
        case .lunch: return "午餐"
        case .dinner: return "晚餐"
        case .snack: return "加餐"
        }
    }

    static func suggested(at date: Date) -> Self {
        switch Day.calendar.component(.hour, from: date) {
        case 5..<11: return .breakfast
        case 11..<15: return .lunch
        case 17..<21: return .dinner
        default: return .snack
        }
    }
}

struct Food: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var portion: String
    var kcal: Double
    var protein: Double?
    var carbs: Double?
    var fat: Double?

    var valid: Bool {
        !name.trimmed.isEmpty && name.count <= 100 && portion.count <= 100 &&
        (0...10_000).contains(kcal) &&
        [protein, carbs, fat].compactMap { $0 }.allSatisfy { (0...2_000).contains($0) }
    }
}

struct Meal: Identifiable, Codable, Equatable {
    var id = UUID()
    var day: Day
    var minute: Int
    var type: MealType
    var foods: [Food]
    var note = ""
    var sourceText = ""
    var uncertainties: [String] = []
    var menuID: UUID?

    var kcal: Double { foods.reduce(0) { $0 + $1.kcal } }
    var summary: String { foods.map(\.name).joined(separator: "、") }
    var time: String { String(format: "%02d:%02d", minute / 60, minute % 60) }

    var valid: Bool {
        day.valid && (0..<1440).contains(minute) && (1...40).contains(foods.count)
        && Set(foods.map(\.id)).count == foods.count && foods.allSatisfy(\.valid)
        && kcal <= 20_000 && note.count <= 500 && sourceText.count <= 2_000
        && uncertainties.count <= 40 && uncertainties.allSatisfy { $0.count <= 300 }
    }

    static func new(day: Day, type: MealType? = nil, now: Date = Date()) -> Self {
        let kind = type ?? .suggested(at: now)
        let parts = Day.calendar.dateComponents([.hour, .minute], from: now)
        let minute = Day(now) == day
            ? (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            : [MealType.breakfast: 480, .lunch: 720, .dinner: 1080, .snack: 930][kind] ?? 720
        return Meal(day: day, minute: minute, type: kind, foods: [])
    }

    func repeated(on day: Day, now: Date = Date()) -> Meal {
        var result = Meal.new(day: day, type: type, now: now)
        result.foods = foods.map { food in
            var copy = food
            copy.id = UUID()
            return copy
        }
        return result
    }

    func asMenuEntry(weekday: Int) -> MenuEntry {
        var copy = repeated(on: day)
        copy.minute = minute
        copy.note = note
        copy.sourceText = sourceText
        copy.uncertainties = uncertainties
        copy.menuID = nil
        return MenuEntry(weekday: weekday, recipe: copy)
    }
}

struct MenuEntry: Codable, Identifiable, Equatable {
    let weekday: Int
    let recipe: Meal
    var id: UUID { recipe.id }

    var valid: Bool { (0...6).contains(weekday) && recipe.menuID == nil && recipe.valid }

    func draft(on day: Day, now: Date = Date()) -> Meal {
        var result = recipe.repeated(on: day, now: now)
        result.menuID = id
        result.note = recipe.note
        result.sourceText = recipe.sourceText
        result.uncertainties = recipe.uncertainties
        return result
    }
}

struct Nutrients {
    let foods: [Food]
    init(_ meals: [Meal]) { foods = meals.flatMap(\.foods) }

    var kcal: Int { Int(foods.reduce(0) { $0 + $1.kcal }.rounded()) }

    func amount(_ nutrient: KeyPath<Food, Double?>) -> Double? {
        let known = foods.compactMap { $0[keyPath: nutrient] }
        return known.isEmpty ? nil : known.reduce(0, +)
    }

    var partial: Bool { foods.contains { $0.protein == nil || $0.carbs == nil || $0.fat == nil } }
}
