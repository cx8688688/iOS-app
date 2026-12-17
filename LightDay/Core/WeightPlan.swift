import Foundation

enum Sex: String, CaseIterable, Codable {
    case female = "女"
    case male = "男"
}

enum Activity: String, CaseIterable, Codable {
    case sedentary = "久坐为主"
    case light = "轻度活动"
    case moderate = "中度活动"
    case active = "高强度体力"

    var multiplier: Double {
        switch self {
        case .sedentary: return 1.2
        case .light: return 1.375
        case .moderate: return 1.55
        case .active: return 1.725
        }
    }
}

enum Habit: String, CaseIterable, Codable, Identifiable {
    case vegetables = "正餐加一份蔬菜"
    case drink = "用白水替换一杯甜饮"
    case walk = "出门散步"
    case rest = "按计划上床休息"
    var id: Self { self }
    var symbol: String {
        switch self {
        case .vegetables: return "leaf.fill"
        case .drink: return "waterbottle.fill"
        case .walk: return "figure.walk"
        case .rest: return "moon.stars.fill"
        }
    }
}

struct WeightPlan: Codable, Equatable {
    let sex: Sex
    let age: Int
    let height: Double
    let startingKg: Double
    let goalKg: Double
    let weeks: Int
    let activity: Activity
    var habits: [Habit] = [.vegetables, .walk]
    var walkingDays: Set<Int> = [0, 2, 4, 6]

    func bmi(_ kg: Double) -> Double { kg / pow(height / 100, 2) }

    var validation: String? {
        guard (18...79).contains(age) else { return "热量计划开放给 18 至 79 岁的成年人。可返回首页继续记录。" }
        guard (120...230).contains(height) else { return "请按厘米填写身高，支持 120 到 230 厘米。" }
        guard (30...350).contains(startingKg), (30...350).contains(goalKg) else {
            return "请核对起始和目标体重，单位为公斤。"
        }
        guard goalKg < startingKg else { return "减重目标需低于起始体重。" }
        guard bmi(goalKg) >= 18.5 else { return "目标对应的 BMI 低于 18.5。请调整目标或只做记录。" }
        guard (2...52).contains(weeks) else { return "请选择 2 到 52 周的复盘周期。" }
        let minimum = Int(ceil((startingKg - goalKg) / 0.9 - 0.000001))
        guard weeks >= minimum else {
            if minimum > 52 { return "跨度过大，请先设一个更近的阶段目标。" }
            return "当前节奏过快。请延长到至少 \(minimum) 周，或把目标调近一些。"
        }
        guard Set(habits).count == habits.count,
              walkingDays.allSatisfy({ (0...6).contains($0) }),
              !habits.contains(.walk) || !walkingDays.isEmpty else {
            return "选择散步后，请至少选一天。"
        }
        return nil
    }

    func scheduled(on day: Day) -> [Habit] {
        habits.filter { $0 != .walk || walkingDays.contains(day.weekday) }
    }

    func estimate(activeKcal: Double? = nil) -> EnergyReference? {
        guard validation == nil else { return nil }
        let base = 10 * startingKg + 6.25 * height - 5 * Double(age)
        let resting = Int((base + (sex == .male ? 5 : -161)).rounded())
        let baseline = Int((Double(resting) * activity.multiplier).rounded())
        let active = activeKcal.flatMap { (0...30_000).contains($0) ? Int($0.rounded()) : nil }
        let extra = max(0, (active ?? 0) - max(0, baseline - resting))
        let requested = max(1, Int(((startingKg - goalKg) * 7700 / Double(weeks * 7)).rounded()))
        let adjustment = min(requested, 500, Int(Double(baseline) * 0.15), baseline - max(1500, resting))
        guard adjustment > 0 else { return nil }
        return EnergyReference(resting: resting, baseline: baseline, active: active, extra: extra,
                               adjustment: adjustment, limited: adjustment < requested)
    }
}

struct EnergyReference: Equatable {
    let resting: Int
    let baseline: Int
    let active: Int?
    let extra: Int
    let adjustment: Int
    let limited: Bool
    var total: Int { baseline - adjustment + extra }
}

struct Schedule: Codable, Equatable {
    let start: Day
    var plan: WeightPlan?
    var reviewDay: Day { start.adding((plan?.weeks ?? 0) * 7) }

    func state(on day: Day, minimumKg: Double?) -> PlanState {
        guard let plan, day >= start else { return .inactive }
        if let minimumKg, minimumKg <= plan.goalKg { return .reached }
        if day >= reviewDay { return .review }
        return .active
    }
}

enum PlanState: Equatable {
    case inactive, active, reached, review
    var message: String {
        switch self {
        case .inactive: return "设置减重计划"
        case .active: return "查看计划"
        case .reached: return "已到目标，暂停热量缺口"
        case .review: return "周期已结束，去复盘"
        }
    }
}

struct PlanProgress {
    let plan: WeightPlan
    let schedule: Schedule
    let state: PlanState
    let latest: WeighIn?
    let dayNumber: Int
    var current: Double { latest?.kg ?? plan.startingKg }

    init?(_ diary: Diary, on day: Day) {
        guard let schedule = diary.schedule(day), let plan = schedule.plan else { return nil }
        self.plan = plan
        self.schedule = schedule
        self.state = diary.planState(day)
        self.latest = diary.latest(through: day).flatMap { $0.day >= schedule.start ? $0 : nil }
        self.dayNumber = schedule.start.distance(to: day) + 1
    }

    var fraction: Double {
        if state == .reached { return 1 }
        return min(1, max(0, (plan.startingKg - current) / (plan.startingKg - plan.goalKg)))
    }

    var percent: Int { state == .reached ? 100 : min(99, Int((fraction * 100).rounded())) }
}
