import Foundation

struct WeighIn: Codable, Equatable, Identifiable {
    let day: Day
    let kg: Double
    var id: Day { day }
}

struct Drink: Codable, Equatable, Identifiable {
    var id = UUID()
    let day: Day
    let ml: Int
}

struct HabitCheck: Codable, Hashable {
    let day: Day
    let habit: Habit
}

struct Diary: Equatable, Codable {
    private(set) var version = 1
    private(set) var meals = [Meal]()
    private(set) var weights = [WeighIn]()
    private(set) var drinks = [Drink]()
    private(set) var schedules = [Schedule]()
    private(set) var checks = Set<HabitCheck>()
    private var menu: [MenuEntry]?
    private var moods: [MoodEntry]?
    private var bodyChecks: [BodyCheck]?

    var weeklyMenu: [MenuEntry] { menu ?? [] }

    func menuEntry(_ type: MealType, weekday: Int) -> MenuEntry? {
        weeklyMenu.first { $0.weekday == weekday && $0.recipe.type == type }
    }

    mutating func scheduleMeal(_ entry: MenuEntry) {
        menu = weeklyMenu.filter { $0.weekday != entry.weekday || $0.recipe.type != entry.recipe.type } + [entry]
    }

    mutating func unscheduleMeal(_ id: UUID) {
        menu?.removeAll { $0.id == id }
    }

    mutating func copyMenu(from sourceWeekday: Int, to targetWeekdays: [Int]) {
        let sourceEntries = weeklyMenu.filter { $0.weekday == sourceWeekday }
        guard !sourceEntries.isEmpty else { return }
        for target in targetWeekdays where (0...6).contains(target) && target != sourceWeekday {
            for entry in sourceEntries {
                scheduleMeal(entry.recipe.asMenuEntry(weekday: target))
            }
        }
    }

    func entries(_ day: Day) -> [Meal] {
        meals.filter { $0.day == day }.sorted { $0.minute < $1.minute }
    }

    func previousMeal(_ type: MealType, before day: Day) -> Meal? {
        meals.lazy.filter { $0.type == type && $0.day < day }.max {
            ($0.day, $0.minute) < ($1.day, $1.minute)
        }
    }

    func nextMealType(on day: Day, now: Date = Date()) -> MealType {
        let logged = Set(entries(day).map(\.type))
        if day == Day(now) {
            let suggested = MealType.suggested(at: now)
            if !logged.contains(suggested) { return suggested }
        }
        for type in [MealType.breakfast, .lunch, .dinner] where !logged.contains(type) {
            return type
        }
        return .snack
    }

    func weight(_ day: Day) -> Double? {
        weights.first { $0.day == day }?.kg
    }

    func latest(through day: Day) -> WeighIn? {
        weights.last { $0.day <= day }
    }

    func water(_ day: Day) -> Int {
        drinks.lazy.filter { $0.day == day }.reduce(0) { $0 + $1.ml }
    }

    func hasEntry(_ day: Day) -> Bool {
        weight(day) != nil || meals.contains { $0.day == day } ||
        drinks.contains { $0.day == day } || checks.contains { $0.day == day } ||
        mood(day) != nil || bodyCheck(day) != nil
    }

    func mood(_ day: Day) -> Mood? {
        moods?.first { $0.day == day }?.mood
    }

    func bodyCheck(_ day: Day) -> BodyCheck? {
        bodyChecks?.first { $0.day == day }
    }

    mutating func setMood(_ value: Mood?, on day: Day) {
        var entries = (moods ?? []).filter { $0.day != day }
        if let value { entries.append(MoodEntry(day: day, mood: value)) }
        moods = entries.isEmpty ? nil : entries
    }

    mutating func setBodyCheck(_ check: BodyCheck) {
        bodyChecks = (bodyChecks ?? []).filter { $0.day != check.day } + [check]
    }

    mutating func removeBodyCheck(_ day: Day) {
        bodyChecks?.removeAll { $0.day == day }
        if bodyChecks?.isEmpty == true { bodyChecks = nil }
    }

    func schedule(_ day: Day) -> Schedule? {
        schedules.last { $0.start <= day }
    }

    func planState(_ day: Day) -> PlanState {
        guard let schedule = schedule(day) else { return .inactive }
        let low = weights.lazy.filter { $0.day >= schedule.start && $0.day <= day }.map(\.kg).min()
        return schedule.state(on: day, minimumKg: low)
    }

    func reference(_ day: Day, activeKcal: Double? = nil) -> EnergyReference? {
        guard planState(day) == .active else { return nil }
        return schedule(day)?.plan?.estimate(activeKcal: activeKcal)
    }

    func habits(_ day: Day) -> [Habit] {
        guard let schedule = schedule(day), day < schedule.reviewDay else { return [] }
        return schedule.plan?.scheduled(on: day) ?? []
    }

    mutating func set(_ meal: Meal) {
        meals.removeAll { $0.id == meal.id }
        meals.append(meal)
    }

    mutating func removeMeal(_ id: UUID) {
        meals.removeAll { $0.id == id }
    }

    mutating func weigh(_ kg: Double?, on day: Day) {
        weights.removeAll { $0.day == day }
        if let kg {
            weights.append(WeighIn(day: day, kg: kg))
            weights.sort { $0.day < $1.day }
        }
    }

    mutating func log(_ drink: Drink) {
        drinks.removeAll { $0.id == drink.id }
        drinks.append(drink)
    }

    mutating func removeDrink(_ id: UUID) {
        drinks.removeAll { $0.id == id }
    }

    mutating func setPlan(_ plan: WeightPlan?, on day: Day) {
        schedules.removeAll { $0.start == day }
        schedules.append(Schedule(start: day, plan: plan))
        schedules.sort { $0.start < $1.start }
    }

    mutating func setChecked(_ checked: Bool, habit: Habit, on day: Day) {
        let key = HabitCheck(day: day, habit: habit)
        if checked && habits(day).contains(habit) { checks.insert(key) }
        else { checks.remove(key) }
    }

    func validated() throws {
        guard version == 1 else { throw InputError("记录来自其他版本，请更新 Poise 后再试。") }
        guard Set(meals.map(\.id)).count == meals.count, meals.allSatisfy(\.valid) else {
            throw InputError("请核对食物名称、份量、热量和营养素。每餐最多 40 项。")
        }
        let slots = weeklyMenu.map { "\($0.weekday)-\($0.recipe.type.rawValue)" }
        guard Set(slots).count == slots.count, Set(weeklyMenu.map(\.id)).count == weeklyMenu.count,
              weeklyMenu.allSatisfy(\.valid) else { throw InputError("请核对每周餐单的星期、餐次和食物。") }
        let linked = meals.compactMap { meal in meal.menuID.map { "\(meal.day.iso)-\($0)" } }
        guard Set(linked).count == linked.count else { throw InputError("这天已按此餐单记录过，请在饮食页修改原记录。") }
        let weightDays = weights.map(\.day)
        guard weightDays.sorted() == weightDays, Set(weightDays).count == weights.count,
              weights.allSatisfy({ $0.day.valid && (15...500).contains($0.kg) }) else {
            throw InputError("请核对称重日期与体重，单位为公斤。")
        }
        guard Set(drinks.map(\.id)).count == drinks.count,
              drinks.allSatisfy({ $0.day.valid && (1...3000).contains($0.ml) }) else {
            throw InputError("每次饮水记录支持 1 到 3000 毫升。")
        }
        let moodDays = (moods ?? []).map(\.day)
        let assessments = bodyChecks ?? []
        guard Set(moodDays).count == moodDays.count, moodDays.allSatisfy(\.valid),
              Set(assessments.map(\.day)).count == assessments.count, assessments.allSatisfy(\.valid) else {
            throw InputError("请核对心情和身体评估的日期与记录。")
        }
        let starts = schedules.map(\.start)
        guard starts.sorted() == starts, Set(starts).count == starts.count,
              starts.allSatisfy(\.valid), checks.allSatisfy({ $0.day.valid }) else {
            throw InputError("记录日期有误，请检查。")
        }
        for plan in schedules.compactMap(\.plan) {
            if let problem = plan.validation { throw InputError(problem) }
            guard plan.estimate() != nil else {
                throw InputError("当前参数不适合自动估算减重热量。仍可继续记录。")
            }
        }
    }
}

struct DiaryFile {
    let url: URL?

    func load() throws -> Diary {
        guard let url else { return Diary() }
        do {
            let diary = try JSONDecoder().decode(Diary.self, from: Data(contentsOf: url))
            try diary.validated()
            return diary
        } catch CocoaError.fileReadNoSuchFile {
            return Diary()
        }
    }

    func saving(_ current: Diary, edit: (inout Diary) -> Void = { _ in }) throws -> Diary {
        var next = current
        edit(&next)
        try next.validated()
        if let url {
            let data = try JSONEncoder().encode(next)
            #if os(iOS)
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            #else
            try data.write(to: url, options: .atomic)
            #endif
        }
        return next
    }

    func loadInBackground() async throws -> Diary {
        try await Task.detached(priority: .userInitiated) { try load() }.value
    }

    func saveInBackground(_ snapshot: Diary) async throws -> Diary {
        try await Task.detached(priority: .userInitiated) { try saving(snapshot) }.value
    }
}
