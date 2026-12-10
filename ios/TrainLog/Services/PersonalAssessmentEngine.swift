import Foundation

struct HealthSnapshot: Equatable {
    var todayActiveBurnKcal: Double?
    var sevenDayAvgActiveBurnKcal: Double?
    var lastNightSleepHours: Double?
    var restingHeartRateBPM: Double?
    var latestWeightKg: Double?
}

enum ReadinessLevel: String {
    case optimal = "状态极佳"
    case steady = "状态良好"
    case fatigued = "建议减载恢复"
}

struct PersonalAssessment: Equatable {
    let score: Int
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
        profile: BodyProfile
    ) -> PersonalAssessment {
        var score = 80
        var highlights: [String] = []
        var trainingNotes: [String] = []
        var dietNotes: [String] = []

        if let sleep = health.lastNightSleepHours {
            let formatted = String(format: "%.1f", sleep)
            highlights.append("昨晚睡眠 \(formatted) 小时")
            if sleep >= 7.5 {
                score += 10
                trainingNotes.append("睡眠充足，适合冲击正式组重量或进阶容量。")
            } else if sleep >= 6.0 {
                trainingNotes.append("睡眠中等，按模板正常完成，核心动作先做足 2 组热身。")
            } else {
                score -= 18
                trainingNotes.append("昨晚睡眠偏少（\(formatted)h），建议适当多加 1 组热身、避免盲目冲极限重量。")
            }
        } else {
            highlights.append("未读取到睡眠数据（连接苹果健康可解锁恢复评估）")
        }

        if let rhr = health.restingHeartRateBPM {
            highlights.append("静息心率 \(Int(rhr.rounded())) bpm")
            if rhr > 78 {
                score -= 10
                trainingNotes.append("静息心率偏高，注意组间多休 30 秒并关注体感。")
            } else if rhr <= 62 {
                score += 6
            }
        }

        if let avgBurn = health.sevenDayAvgActiveBurnKcal, avgBurn > 0 {
            highlights.append("近 7 日均活动消耗 \(Int(avgBurn.rounded())) kcal")
            if avgBurn > 600 && profile.dietGoal == .cut {
                dietNotes.append("近期活动消耗较高且处于减脂期，练前/练后优先保证碳水与蛋白质，避免过度掉肌。")
            }
        }

        if weeklyWorkoutCount >= 5 {
            score -= 8
            highlights.append("近 7 天已练 \(weeklyWorkoutCount) 次")
            trainingNotes.append("本周训练频次较高，可安排一次轻重量或核心/拉伸日促进恢复。")
        } else {
            highlights.append("近 7 天已练 \(weeklyWorkoutCount) 次")
        }

        if budget.isOverBudget {
            dietNotes.append("今日已超出\(profile.dietGoal.displayName)上限 \(Int(abs(budget.remainingKcal))) kcal，下一餐以高蛋白低脂为主。")
        } else if budget.consumedKcal == 0 {
            dietNotes.append("今日上限 \(Int(budget.recommendedMaxKcal)) kcal（\(profile.dietGoal.displayName)模式），记得按餐拍照或文字记录。")
        } else {
            dietNotes.append("今日还可摄入 \(Int(budget.remainingKcal)) kcal，按\(profile.dietGoal.displayName)节奏推进即可。")
        }

        let clampedScore = max(35, min(98, score))
        let level: ReadinessLevel
        let headline: String
        if clampedScore >= 82 {
            level = .optimal
            headline = "恢复充分，今天适合高质量进阶训练"
        } else if clampedScore >= 65 {
            level = .steady
            headline = "状态平稳，按计划推进并做好热身"
        } else {
            level = .fatigued
            headline = "疲劳信号偏高，建议降强度或安排主动恢复"
        }

        return PersonalAssessment(
            score: clampedScore,
            level: level,
            headline: headline,
            trainingAdvice: trainingNotes.isEmpty ? "先完成 1–2 组渐进热身，再按正式组稳步推进。" : trainingNotes.joined(separator: " "),
            dietAdvice: dietNotes.joined(separator: " "),
            highlights: highlights
        )
    }

    static func buildPromptContext(
        assessment: PersonalAssessment,
        health: HealthSnapshot,
        budget: DailyCalorieBudget,
        profile: BodyProfile
    ) -> String {
        var lines: [String] = [
            "身体档案：\(profile.sex.displayName)，\(profile.age)岁，\(Int(profile.heightCm))cm，\(String(format: "%.1f", profile.weightKg))kg，目标模式：\(profile.dietGoal.displayName)",
            "今日热量预算：上限 \(Int(budget.recommendedMaxKcal)) kcal，已摄入 \(Int(budget.consumedKcal)) kcal，剩余 \(Int(budget.remainingKcal)) kcal",
            "本地评估：\(assessment.score)分（\(assessment.level.rawValue)）"
        ]
        if let sleep = health.lastNightSleepHours {
            lines.append("昨晚睡眠：\(String(format: "%.1f", sleep)) 小时")
        }
        if let rhr = health.restingHeartRateBPM {
            lines.append("静息心率：\(Int(rhr.rounded())) bpm")
        }
        if let burn = health.todayActiveBurnKcal {
            lines.append("今日苹果健康活动消耗：\(Int(burn.rounded())) kcal")
        }
        return lines.joined(separator: "\n")
    }
}
