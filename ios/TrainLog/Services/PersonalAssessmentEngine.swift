import Foundation

struct HealthDay: Identifiable, Equatable {
    let date: Date
    let activeKcal: Double?
    let restingBPM: Double?
    var id: Date { date }

    func activity(on day: Date, calendar: Calendar = .current) -> Double? {
        date == calendar.startOfDay(for: day) ? activeKcal : nil
    }
}

struct HealthSnapshot: Equatable {
    var todayActiveBurnKcal: Double?
    var lastNightSleepHours: Double?
    var restingHeartRateBPM: Double?
    var latestWeightKg: Double?
    var weightDate: Date?
    var previousDays: [HealthDay] = []

    var activityAverage: (value: Double?, count: Int) {
        HealthSummary.recordedMean(previousDays.map(\.activeKcal))
    }

    var restingAverage: (value: Double?, count: Int) {
        HealthSummary.recordedMean(previousDays.map(\.restingBPM))
    }

    var hasData: Bool {
        [todayActiveBurnKcal, activityAverage.value, lastNightSleepHours,
         restingHeartRateBPM, latestWeightKg, restingAverage.value].contains { $0 != nil }
    }
}

enum HealthSummary {
    static func previousDays(
        before date: Date, activity: [Date: Double], restingHeart: [Date: Double], calendar: Calendar = .current
    ) -> [HealthDay] {
        let today = calendar.startOfDay(for: date)
        return (-7 ... -1).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            let energy = activity[day].flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
            let pulse = restingHeart[day].flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
            return HealthDay(date: day, activeKcal: energy, restingBPM: pulse)
        }
    }

    static func sleepWindow(at date: Date, calendar: Calendar = .current) -> DateInterval? {
        let today = calendar.startOfDay(for: date)
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
              let start = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: yesterday),
              let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: today) else { return nil }
        return DateInterval(start: start, end: min(noon, date))
    }

    static func sleepWindows(
        through date: Date, count: Int, calendar: Calendar = .current
    ) -> [(day: Date, window: DateInterval)] {
        let today = calendar.startOfDay(for: date)
        return (0..<max(0, count)).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today),
                  let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day),
                  let window = sleepWindow(at: min(noon, date), calendar: calendar) else { return nil }
            return (day, window)
        }
    }

    static func sleepHours(_ intervals: [DateInterval], in window: DateInterval) -> Double? {
        var end = window.start
        var seconds: TimeInterval = 0
        for interval in intervals.sorted(by: { $0.start < $1.start }) {
            let lower = max(interval.start, end)
            let upper = min(interval.end, window.end)
            if upper > lower {
                seconds += upper.timeIntervalSince(lower)
                end = upper
            }
        }
        return seconds > 0 ? seconds / 3600 : nil
    }

    static func recordedMean(_ days: [Double?]) -> (value: Double?, count: Int) {
        let values = days.compactMap { $0 }.filter { $0.isFinite && $0 >= 0 }
        guard !values.isEmpty else { return (nil, 0) }
        return (values.reduce(0, +) / Double(values.count), values.count)
    }
}

enum ReadinessLevel: String {
    case insufficient = "数据不足"
    case optimal = "状态较好"
    case steady = "状态平稳"
    case fatigued = "建议关注恢复"
}

struct PersonalAssessment: Equatable {
    let score: Int?
    let level: ReadinessLevel
    let headline: String
    let trainingAdvice: String
    let dietAdvice: String
    let highlights: [String]
}

enum PersonalAssessmentEngine {
    static func evaluate(
        health: HealthSnapshot,
        weeklyWorkoutCount: Int,
        budget: DailyCalorieBudget,
        mealCount: Int,
        profile: BodyProfile
    ) -> PersonalAssessment {
        var highlights: [String] = []
        let sleep = health.lastNightSleepHours.flatMap { $0.isFinite && $0 > 0 && $0 <= 24 ? $0 : nil }
        let heartRate = health.restingHeartRateBPM.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        if let sleep {
            highlights.append("昨夜睡眠 \(String(format: "%.1f", sleep)) 小时")
        } else {
            highlights.append("未读到昨夜睡眠")
        }
        if let heartRate {
            highlights.append("今日静息心率 \(String(format: "%.0f", heartRate)) 次/分")
        } else {
            highlights.append("未读到今日静息心率")
        }
        if let active = health.todayActiveBurnKcal {
            highlights.append("今日活动消耗 \(String(format: "%.0f", active)) kcal")
        }
        if let weight = health.latestWeightKg, let date = health.weightDate {
            highlights.append("健康记录体重 \(String(format: "%.1f", weight)) kg（\(date.formatted(date: .abbreviated, time: .omitted))），未改动档案")
        }
        highlights.append("本周已完成 \(weeklyWorkoutCount) 次训练")

        let diet: String
        if !profile.hasProfile {
            diet = "今日已记录 \(Int(budget.consumedKcal)) kcal。确认身体档案后可查看个人热量参考。"
        } else if profile.age < 18 {
            diet = "今日已记录 \(Int(budget.consumedKcal)) kcal。成人热量估算不适用于未成年人。"
        } else if mealCount == 0 {
            diet = "今天还没有记录饮食。可以拍照或手动记一餐。"
        } else if budget.remainingKcal == 0 {
            diet = "今日记录 \(Int(budget.consumedKcal)) kcal，与参考目标相同。食物份量和运动消耗都是估算值。"
        } else {
            let difference = budget.isOverBudget ? "高于" : "低于"
            diet = "今日记录 \(Int(budget.consumedKcal)) kcal，\(difference)参考目标 \(Int(abs(budget.remainingKcal))) kcal。食物份量和运动消耗都是估算值。"
        }

        guard let sleep, heartRate != nil else {
            return PersonalAssessment(
                score: nil, level: .insufficient,
                headline: "睡眠或静息心率缺失，暂不评分",
                trainingAdvice: "可查看本周训练量和身体感受。缺少记录或没有读取权限时，仍可正常记训练和饮食。",
                dietAdvice: diet, highlights: highlights
            )
        }

        var score = 80
        if sleep >= 7.5 { score += 10 }
        if sleep < 6 { score -= 18 }
        if weeklyWorkoutCount >= 5 { score -= 8 }
        let level: ReadinessLevel = score >= 82 ? .optimal : (score >= 65 ? .steady : .fatigued)
        let headline: String
        let advice: String
        switch level {
        case .optimal:
            headline = "睡眠记录较充足，先看看今天的计划"
            advice = "按计划热身，再根据当下感受决定是否调整重量。"
        case .steady:
            headline = "查看本周训练量，按感受调整"
            advice = "关注热身时的身体感受，训练中可随时调整组数和重量。"
        case .fatigued, .insufficient:
            headline = "留意睡眠和疲劳感，今天可安排轻松一些"
            advice = "可考虑减少正式组或安排休息。若有不适，请停止训练。"
        }
        return PersonalAssessment(
            score: score, level: level, headline: headline, trainingAdvice: advice,
            dietAdvice: diet, highlights: highlights
        )
    }
}
