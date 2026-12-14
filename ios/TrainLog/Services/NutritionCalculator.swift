import Foundation

struct DailyCalorieBudget: Equatable {
    let bmrKcal: Double
    let baseTdeeKcal: Double
    let workoutBonusKcal: Double
    let healthKitActiveBurn: Double?
    let goalDeltaKcal: Int
    let recommendedMaxKcal: Double
    let consumedKcal: Double
    let remainingKcal: Double

    var estimatedDailyActivityKcal: Double { max(0, baseTdeeKcal - bmrKcal) }
    var sourceLabel: String { healthKitActiveBurn == nil ? "训练估算" : "苹果健康" }
    var isFloorApplied: Bool { recommendedMaxKcal > baseTdeeKcal + workoutBonusKcal + Double(goalDeltaKcal) }

    var consumedRatio: Double {
        recommendedMaxKcal > 0 ? consumedKcal / recommendedMaxKcal : 0
    }

    var progressFraction: Double { min(1, consumedRatio) }

    var isOverBudget: Bool {
        remainingKcal < 0
    }
}

enum NutritionCalculator {
    static let calculationFloorKcal: Double = 1200

    static func calculateBMR(profile: BodyProfile) -> Double {
        let weight = max(30, profile.weightKg)
        let height = max(100, profile.heightCm)
        let age = Double(max(12, profile.age))

        let base = 10.0 * weight + 6.25 * height - 5.0 * age
        switch profile.sex {
        case .male:
            return base + 5.0
        case .female:
            return base - 161.0
        }
    }

    static func estimateWorkoutBurnKcal(sessions: [WorkoutSession], bodyWeightKg: Double) -> Double {
        let weight = max(30, bodyWeightKg)
        var totalBurn: Double = 0

        for session in sessions where session.status == .completed {
            let stats = WorkoutEngine.calculateStats(for: session)
            guard stats.totalCompletedSets > 0 else { continue }

            let durationSeconds: TimeInterval
            if let end = session.endedAt, end > session.startedAt {
                durationSeconds = end.timeIntervalSince(session.startedAt)
            } else {
                durationSeconds = 0
            }

            let hours = durationSeconds / 3600.0
            let byDuration = hours >= (5.0 / 60.0) ? (4.5 * weight * hours) : 0
            let bySets = Double(stats.completedWorkingSets) * 10.0 + Double(stats.completedWarmupSets) * 4.0

            totalBurn += max(byDuration, bySets)
        }

        return totalBurn.rounded()
    }

    static func dailySummary(
        on date: Date, profile: BodyProfile, sessions: [WorkoutSession],
        meals: [MealEntry], healthKitActiveBurn: Double?, calendar: Calendar = .current
    ) -> (meals: [MealEntry], budget: DailyCalorieBudget) {
        let dayMeals = meals.filter { calendar.isDate($0.loggedAt, inSameDayAs: date) }
        let consumed = dayMeals.reduce(0.0) { $0 + $1.totalKcal }
        let activity = healthKitActiveBurn.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
        let estimate = activity == nil ? estimateWorkoutBurnKcal(
            sessions: sessions.filter { calendar.isDate($0.startedAt, inSameDayAs: date) },
            bodyWeightKg: profile.weightKg
        ) : 0
        let budget = calculateDailyBudget(
            profile: profile, todayWorkoutBurnKcal: estimate,
            todayConsumedKcal: consumed, healthKitActiveBurn: activity
        )
        return (dayMeals, budget)
    }

    static func calculateDailyBudget(
        profile: BodyProfile,
        todayWorkoutBurnKcal: Double,
        todayConsumedKcal: Double,
        healthKitActiveBurn: Double? = nil
    ) -> DailyCalorieBudget {
        let bmr = calculateBMR(profile: profile).rounded()
        let baseTdee = (bmr * profile.activityLevel.multiplier).rounded()
        let active = healthKitActiveBurn.flatMap { $0.isFinite && $0 >= 0 ? $0.rounded() : nil }
        let includedActivity = max(0, baseTdee - bmr)
        let workoutBonus = active.map { max(0, $0 - includedActivity) }
            ?? (todayWorkoutBurnKcal.isFinite ? max(0, todayWorkoutBurnKcal).rounded() : 0)
        let delta = profile.effectiveDeltaKcal
        let rawMax = baseTdee + workoutBonus + Double(delta)
        let recommendedMax = max(calculationFloorKcal, rawMax).rounded()
        let consumed = max(0, todayConsumedKcal).rounded()
        let remaining = (recommendedMax - consumed).rounded()

        return DailyCalorieBudget(
            bmrKcal: bmr,
            baseTdeeKcal: baseTdee,
            workoutBonusKcal: workoutBonus,
            healthKitActiveBurn: active,
            goalDeltaKcal: delta,
            recommendedMaxKcal: recommendedMax,
            consumedKcal: consumed,
            remainingKcal: remaining
        )
    }
}
