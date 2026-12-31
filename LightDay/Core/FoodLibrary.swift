import Foundation

struct Ingredient: Identifiable {
    var id: String { name }
    let name: String
    let kcal: Double
    let protein: Double?
    let fat: Double?
    let carbs: Double?

    init(_ name: String, _ kcal: Double, _ protein: Double? = nil, _ fat: Double? = nil, _ carbs: Double? = nil) {
        self.name = name
        self.kcal = kcal
        self.protein = protein
        self.fat = fat
        self.carbs = carbs
    }

    func food(grams: Double) -> Food? {
        guard (1...3_000).contains(grams) else { return nil }
        func scaled(_ value: Double) -> Double { (value * grams / 10).rounded() / 10 }
        let result = Food(name: name, portion: "\(grams.compact) 克", kcal: scaled(kcal),
                          protein: protein.map(scaled), carbs: carbs.map(scaled), fat: fat.map(scaled))
        return result.valid ? result : nil
    }

    static let library: [Ingredient] = [
        Ingredient("米饭（熟）", 116),
        Ingredient("馒头", 223),
        Ingredient("鸡蛋", 139, 13.1, 8.6, 2.4),
        Ingredient("全脂鲜牛奶", 65, 3.3, 3.6, 4.9),
        Ingredient("酸奶", 70, 3.2, 1.9, 10),
        Ingredient("鲜玉米", 112, 4, 1.2, 22.8),
        Ingredient("土豆", 81, 2.6, 0.2, 17.8),
        Ingredient("红薯", 61, 0.7, 0.2, 15.3),
        Ingredient("瘦猪肉", 143, 20.3, 6.2, 1.5),
        Ingredient("牛肉（烤、瘦）", 113, 21.3, 2.5, 1.3),
        Ingredient("带鱼", 108, 17.6, 4.2, 0),
        Ingredient("海虾", 79, 16.8, 0.6, 1.5),
        Ingredient("南豆腐", 87, 5.7, 5.8, 3.9),
        Ingredient("豆腐干", 197, 14.9, 11.3, 9.6),
        Ingredient("西红柿", 23, 1.1, 0.2, 4.9),
        Ingredient("胡萝卜", 32, 1, 0.2, 8.1),
        Ingredient("香菇", 26, 2.2, 0.3, 5.2),
        Ingredient("小白菜", 14, 1.4, 0.3, 2.4),
        Ingredient("苹果", 53, 0.4, 0.2, 13.7),
        Ingredient("香蕉", 93, 1.4, 0.2, 22),
        Ingredient("草莓", 32, 1, 0.2, 7.1),
        Ingredient("橙子", 48, 0.8, 0.2, 11.1),
        Ingredient("腰果", 615, 24, 50.9, 20.4),
        Ingredient("花生仁（生）", 574, 24.8, 44.3, 21.7),
        Ingredient("鸡胸肉", 118, 24.6, 1.9, 0.6),
        Ingredient("燕麦片", 377, 15, 6.7, 66.9),
        Ingredient("全麦面包", 246, 8.5, 2, 48),
        Ingredient("豆浆", 31, 3, 1.6, 1.2),
        Ingredient("西兰花", 36, 4.1, 0.6, 4.3),
        Ingredient("黄瓜", 16, 0.8, 0.2, 2.9),
        Ingredient("三文鱼", 139, 17.2, 7.8, 0),
        Ingredient("蓝莓", 57, 0.7, 0.3, 14.5)
    ]
}

extension MealEstimate {
    static let gramExample = "熟米饭 150 克，鸡蛋 50 克"

    static func fromLibrary(_ description: String) -> MealEstimate? {
        guard description.count <= 2000 else { return nil }
        let lines = description.trimmed.lowercased()
            .replacingOccurrences(of: "牛肉（烤、瘦）", with: "烤瘦牛肉")
            .components(separatedBy: CharacterSet(charactersIn: "，,、;；+\n＋"))
        guard (1...40).contains(lines.count) else { return nil }
        var foods: [Food] = []
        for line in lines {
            let part = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !part.isEmpty,
                  let range = part.range(of: #"[0-9]+(?:\.[0-9]{1,2})?\s*(?:克|g)"#, options: .regularExpression),
                  range.lowerBound == part.startIndex || range.upperBound == part.endIndex,
                  let grams = String(part[range].dropLast()).decimal else { return nil }
            let raw = part.replacingCharacters(in: range, with: "").trimmed
            let name: String
            switch raw {
            case "米饭", "熟米饭", "白米饭", "米饭(熟)": name = "米饭（熟）"
            case "番茄": name = "西红柿"
            case "烤瘦牛肉", "瘦牛肉", "牛肉": name = "牛肉（烤、瘦）"
            case "鸡胸", "鸡胸脯肉": name = "鸡胸肉"
            case "牛奶", "纯牛奶", "鲜牛奶": name = "全脂鲜牛奶"
            case "燕麦", "即食燕麦": name = "燕麦片"
            case "全麦吐司": name = "全麦面包"
            case "原味豆浆", "无糖豆浆": name = "豆浆"
            case "豆腐": name = "南豆腐"
            case "玉米": name = "鲜玉米"
            case "青菜": name = "小白菜"
            case "花生", "花生仁": name = "花生仁（生）"
            case "鲑鱼": name = "三文鱼"
            default: name = raw
            }
            guard let item = Ingredient.library.first(where: { $0.name == name })?.food(grams: grams) else {
                return nil
            }
            foods.append(item)
        }
        return try? checked(foods, warnings: ["按本机食物表和可食重量换算，未计入额外用油或调味料。"])
    }
}

struct FoodRow: Identifiable, Equatable {
    var id = UUID()
    private(set) var original: Food?
    var name = ""
    var portion = ""
    var kcal = ""
    var protein = ""
    var carbs = ""
    var fat = ""

    init() {}

    init(_ food: Food) {
        id = food.id
        original = food
        name = food.name
        portion = food.portion
        kcal = food.kcal.compact
        protein = food.protein?.compact ?? ""
        carbs = food.carbs?.compact ?? ""
        fat = food.fat?.compact ?? ""
    }

    static let scaleFactors: [Double] = [0.5, 0.75, 1, 1.5, 2]

    var currentScale: Double? {
        guard let original, let current = kcal.decimal else { return nil }
        let base = original.portion.isEmpty ? "原份量" : original.portion
        return Self.scaleFactors.first { factor in
            let expectedPortion = factor == 1 ? original.portion : "\(base) × \(factor.compact)"
            return abs(current - original.kcal * factor) < 0.05 && portion == expectedPortion
        }
    }

    mutating func scale(_ factor: Double) {
        guard let original, Self.scaleFactors.contains(factor) else { return }
        let base = original.portion.isEmpty ? "原份量" : original.portion
        portion = factor == 1 ? original.portion : "\(base) × \(factor.compact)"
        kcal = (original.kcal * factor).compact
        protein = original.protein.map { ($0 * factor).compact } ?? ""
        carbs = original.carbs.map { ($0 * factor).compact } ?? ""
        fat = original.fat.map { ($0 * factor).compact } ?? ""
    }

    var food: Food? {
        guard let energy = kcal.decimal else { return nil }
        for value in [protein, carbs, fat] where !value.trimmed.isEmpty && value.decimal == nil { return nil }
        func read(_ value: String, original: Double?) -> Double? {
            if let original, value == original.compact { return original }
            return value.decimal
        }
        let result = Food(id: id, name: name.trimmed, portion: portion.trimmed,
                          kcal: read(kcal, original: original?.kcal) ?? energy,
                          protein: read(protein, original: original?.protein),
                          carbs: read(carbs, original: original?.carbs), fat: read(fat, original: original?.fat))
        return result.valid ? result : nil
    }

    var empty: Bool { [name, portion, kcal, protein, carbs, fat].allSatisfy { $0.trimmed.isEmpty } }
}
