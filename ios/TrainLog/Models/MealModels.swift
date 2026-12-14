import Foundation
import SwiftData

enum MealType: String, Codable, CaseIterable, Identifiable {
    case breakfast
    case lunch
    case dinner
    case snack

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .breakfast: return "早餐"
        case .lunch: return "午餐"
        case .dinner: return "晚餐"
        case .snack: return "加餐"
        }
    }
}

enum BiologicalSex: String, Codable, CaseIterable, Identifiable {
    case male
    case female

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .male: return "男"
        case .female: return "女"
        }
    }
}

enum ActivityLevel: String, Codable, CaseIterable, Identifiable {
    case sedentary
    case light
    case moderate
    case active

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .sedentary: return "久坐办公"
        case .light: return "轻度活动"
        case .moderate: return "中度活动"
        case .active: return "高强度体力"
        }
    }

    var multiplier: Double {
        switch self {
        case .sedentary: return 1.2
        case .light: return 1.375
        case .moderate: return 1.55
        case .active: return 1.725
        }
    }
}

enum DietGoalMode: String, Codable, CaseIterable, Identifiable {
    case cut
    case weightLoss
    case maintain
    case bulk

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .cut: return "减脂"
        case .weightLoss: return "减肥"
        case .maintain: return "维持"
        case .bulk: return "增肌"
        }
    }

    var defaultDeltaKcal: Int {
        switch self {
        case .cut: return -350
        case .weightLoss: return -500
        case .maintain: return 0
        case .bulk: return 300
        }
    }
}

struct BodyProfile: Codable, Equatable {
    var sex: BiologicalSex = .male
    var age: Int = 25
    var heightCm: Double = 175
    var weightKg: Double = 70
    var activityLevel: ActivityLevel = .sedentary
    var dietGoal: DietGoalMode = .maintain
    var customDeltaKcal: Int? = nil
    var confirmed: Bool? = false

    var hasProfile: Bool { confirmed ?? true }
    var showsCalorieTarget: Bool { hasProfile && age >= 18 }

    var effectiveDeltaKcal: Int {
        customDeltaKcal ?? dietGoal.defaultDeltaKcal
    }

    private static let storageKey = "trainlog.bodyProfile.v1"

    static func load() -> BodyProfile {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(BodyProfile.self, from: data) else {
            return BodyProfile()
        }
        return decoded
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}

@Model
final class MealEntry {
    var id: UUID
    var loggedAt: Date
    var mealTypeRaw: String
    var notes: String
    var rawInput: String
    var totalKcal: Double
    var proteinG: Double
    var carbsG: Double
    var fatG: Double

    @Relationship(deleteRule: .cascade, inverse: \FoodItem.meal)
    var items: [FoodItem]

    init(
        id: UUID = UUID(),
        loggedAt: Date = Date(),
        mealType: MealType = .lunch,
        notes: String = "",
        rawInput: String = "",
        totalKcal: Double = 0,
        proteinG: Double = 0,
        carbsG: Double = 0,
        fatG: Double = 0,
        items: [FoodItem] = []
    ) {
        self.id = id
        self.loggedAt = loggedAt
        self.mealTypeRaw = mealType.rawValue
        self.notes = notes
        self.rawInput = rawInput
        self.totalKcal = totalKcal
        self.proteinG = proteinG
        self.carbsG = carbsG
        self.fatG = fatG
        self.items = items
    }

    var mealType: MealType {
        get { MealType(rawValue: mealTypeRaw) ?? .lunch }
        set { mealTypeRaw = newValue.rawValue }
    }

    var sortedItems: [FoodItem] {
        items.sorted { $0.order < $1.order }
    }

    var nutrientSummary: String? {
        let nutrients: [(String, KeyPath<FoodItem, Double?>)] = [
            ("蛋白质", \.proteinG), ("碳水", \.carbsG), ("脂肪", \.fatG)
        ]
        let parts = nutrients.compactMap { name, field -> String? in
            let known = items.compactMap { $0[keyPath: field] }
            guard !known.isEmpty else { return nil }
            let grams = known.reduce(0, +).formatted(.number.precision(.fractionLength(0...1)))
            let coverage = known.count == items.count ? "" : "（\(known.count)/\(items.count) 项）"
            return "\(name) \(grams) g\(coverage)"
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    func recalculateTotals() {
        totalKcal = items.reduce(0) { $0 + max(0, $1.kcal) }
        proteinG = items.reduce(0) { $0 + max(0, $1.proteinG ?? 0) }
        carbsG = items.reduce(0) { $0 + max(0, $1.carbsG ?? 0) }
        fatG = items.reduce(0) { $0 + max(0, $1.fatG ?? 0) }
    }
}

@Model
final class FoodItem {
    var id: UUID
    var order: Int
    var name: String
    var portion: String
    var kcal: Double
    var proteinG: Double?
    var carbsG: Double?
    var fatG: Double?

    var meal: MealEntry?

    init(
        id: UUID = UUID(),
        order: Int,
        name: String,
        portion: String = "",
        kcal: Double,
        proteinG: Double? = nil,
        carbsG: Double? = nil,
        fatG: Double? = nil
    ) {
        self.id = id
        self.order = order
        self.name = name
        self.portion = portion
        self.kcal = kcal
        self.proteinG = proteinG
        self.carbsG = carbsG
        self.fatG = fatG
    }
}
