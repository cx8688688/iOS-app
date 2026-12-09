import Foundation

struct DailyCalorieBudget: Equatable {
    let bmrKcal: Double
    let baseTdeeKcal: Double
    let workoutBonusKcal: Double
    let goalDeltaKcal: Int
    let recommendedMaxKcal: Double
    let consumedKcal: Double
    let remainingKcal: Double

    var isOverBudget: Bool {
        remainingKcal < 0
    }
}

enum NutritionCalculator {
    static let minimumSafeIntakeKcal: Double = 1200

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

    static func calculateDailyBudget(
        profile: BodyProfile,
        todayWorkoutBurnKcal: Double,
        todayConsumedKcal: Double
    ) -> DailyCalorieBudget {
        let bmr = calculateBMR(profile: profile).rounded()
        let baseTdee = (bmr * profile.activityLevel.multiplier).rounded()
        let workoutBonus = max(0, todayWorkoutBurnKcal).rounded()
        let delta = profile.effectiveDeltaKcal
        let rawMax = baseTdee + workoutBonus + Double(delta)
        let recommendedMax = max(minimumSafeIntakeKcal, rawMax).rounded()
        let consumed = max(0, todayConsumedKcal).rounded()
        let remaining = (recommendedMax - consumed).rounded()

        return DailyCalorieBudget(
            bmrKcal: bmr,
            baseTdeeKcal: baseTdee,
            workoutBonusKcal: workoutBonus,
            goalDeltaKcal: delta,
            recommendedMaxKcal: recommendedMax,
            consumedKcal: consumed,
            remainingKcal: remaining
        )
    }
}
