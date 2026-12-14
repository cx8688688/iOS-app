import XCTest
@testable import TrainLog

final class HealthSummaryTests: XCTestCase {
    func testSleepClipsAtNightBoundaryAndDoesNotDoubleCountSources() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 8 * 3600))
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 9)))
        let window = try XCTUnwrap(HealthSummary.sleepWindow(at: now, calendar: calendar))
        XCTAssertEqual(calendar.component(.hour, from: window.start), 18)
        XCTAssertEqual(window.end, now)
        let intervals = [
            DateInterval(start: now.addingTimeInterval(-8 * 3600), duration: 4 * 3600),
            DateInterval(start: now.addingTimeInterval(-6 * 3600), duration: 7 * 3600),
            DateInterval(start: now.addingTimeInterval(-8 * 3600), duration: 4 * 3600),
            DateInterval(start: now.addingTimeInterval(-20 * 3600), duration: 1800)
        ]
        XCTAssertEqual(HealthSummary.sleepHours(intervals, in: window), 8)
        XCTAssertNil(HealthSummary.sleepHours([], in: window))
        let afternoon = try XCTUnwrap(HealthSummary.sleepWindow(at: now.addingTimeInterval(7 * 3600), calendar: calendar))
        XCTAssertEqual(calendar.component(.hour, from: afternoon.end), 12)
    }

    func testMissingDayIsNotCountedAsZero() {
        let result = HealthSummary.recordedMean([400, nil, .nan, 600, nil, .infinity, nil])
        XCTAssertEqual(result.count, 2)
        XCTAssertEqual(result.value, 500)
        XCTAssertNil(HealthSummary.recordedMean([nil, nil]).value)
        XCTAssertEqual(HealthSummary.recordedMean([0, 100]).value, 50)
    }

    func testAssessmentWithoutRecoverySignalsHasNoScore() {
        let profile = BodyProfile()
        let budget = NutritionCalculator.calculateDailyBudget(
            profile: profile, todayWorkoutBurnKcal: 0, todayConsumedKcal: 0
        )
        for metrics in [HealthSnapshot(), HealthSnapshot(lastNightSleepHours: 7),
                        HealthSnapshot(restingHeartRateBPM: 60), HealthSnapshot(lastNightSleepHours: .nan, restingHeartRateBPM: 60)] {
            let result = PersonalAssessmentEngine.evaluate(
                health: metrics, weeklyWorkoutCount: 0, budget: budget, mealCount: 0, profile: profile
            )
            XCTAssertNil(result.score)
            XCTAssertEqual(result.level, .insufficient)
        }
    }

    func testBudgetSeparatesSelectedDayAndNeverAddsWorkoutOnTopOfMeasuredActivity() {
        let now = Date()
        let meal = MealEntry(loggedAt: now, totalKcal: 300)
        let older = MealEntry(loggedAt: now.addingTimeInterval(-2 * 86400), totalKcal: 500)
        let session = WorkoutEngine.startSession(from: WorkoutEngine.sampleTemplates()[0], now: now)
        session.exercises[0].sets[0].isCompleted = true
        session.status = .completed
        session.endedAt = now.addingTimeInterval(3600)
        let profile = BodyProfile()
        let result = NutritionCalculator.dailySummary(
            on: now, profile: profile, sessions: [session], meals: [older, meal], healthKitActiveBurn: 500
        )
        XCTAssertEqual(result.meals.map(\.id), [meal.id])
        XCTAssertEqual(result.budget.consumedKcal, 300)
        XCTAssertEqual(result.budget.workoutBonusKcal, 165)
        XCTAssertEqual(result.budget.recommendedMaxKcal, 2174)
        XCTAssertEqual(result.budget.remainingKcal, 1874)
        XCTAssertEqual(result.budget.consumedRatio, 300.0 / 2174, accuracy: 0.00001)
        let fallback = NutritionCalculator.dailySummary(
            on: now, profile: profile, sessions: [session], meals: [meal], healthKitActiveBurn: nil
        )
        XCTAssertEqual(fallback.budget.workoutBonusKcal, 315)
        let history = NutritionCalculator.dailySummary(
            on: older.loggedAt, profile: profile, sessions: [session], meals: [older, meal], healthKitActiveBurn: nil
        )
        XCTAssertEqual(history.meals.map(\.id), [older.id])
        XCTAssertEqual(history.budget.consumedKcal, 500)
        XCTAssertEqual(history.budget.workoutBonusKcal, 0)
    }

    func testDailyReportDistinguishesNoMealsZeroCaloriesExactTargetAndOverage() {
        var profile = BodyProfile()
        profile.confirmed = true
        func report(_ values: [Double]) -> (DailyCalorieBudget, String) {
            let date = Date()
            let day = NutritionCalculator.dailySummary(
                on: date, profile: profile, sessions: [],
                meals: values.map { MealEntry(loggedAt: date, totalKcal: $0) }, healthKitActiveBurn: 0
            )
            let result = PersonalAssessmentEngine.evaluate(
                health: HealthSnapshot(), weeklyWorkoutCount: 0,
                budget: day.budget, mealCount: day.meals.count, profile: profile
            )
            return (day.budget, result.dietAdvice)
        }
        let (empty, missing) = report([])
        XCTAssertTrue(missing.contains("还没有记录饮食"))
        XCTAssertTrue(report([0]).1.contains("今日记录 0 kcal"))
        let (matched, message) = report([empty.recommendedMaxKcal])
        XCTAssertTrue(message.contains("与参考目标相同"))
        XCTAssertEqual(matched.remainingKcal, 0)
        XCTAssertEqual(matched.consumedRatio, 1)
        let (over, excess) = report([empty.recommendedMaxKcal, 150])
        XCTAssertTrue(excess.contains("高于参考目标 150 kcal"))
        XCTAssertGreaterThan(over.consumedRatio, 1)
        XCTAssertEqual(over.progressFraction, 1)
    }

    func testUnconfirmedAndUnderageProfilesDoNotDisplayAdultTargets() throws {
        var profile = BodyProfile()
        XCTAssertFalse(profile.hasProfile)
        XCTAssertFalse(profile.showsCalorieTarget)
        let budget = NutritionCalculator.calculateDailyBudget(
            profile: profile, todayWorkoutBurnKcal: 100, todayConsumedKcal: 250
        )
        let report = PersonalAssessmentEngine.evaluate(
            health: HealthSnapshot(), weeklyWorkoutCount: 0, budget: budget, mealCount: 1, profile: profile
        )
        XCTAssertTrue(report.dietAdvice.contains("确认身体档案"))
        profile.confirmed = true
        XCTAssertTrue(profile.showsCalorieTarget)
        profile.age = 17
        XCTAssertFalse(profile.showsCalorieTarget)
        let legacy = Data(#"{"sex":"male","age":26,"heightCm":172,"weightKg":67,"activityLevel":"light","dietGoal":"maintain"}"#.utf8)
        let decoded = try JSONDecoder().decode(BodyProfile.self, from: legacy)
        XCTAssertTrue(decoded.showsCalorieTarget)
        XCTAssertEqual(decoded.weightKg, 67)
    }

    func testHistoricalActivityOnlyAppliesToItsOriginalLocalDay() throws {
        var shanghai = Calendar(identifier: .gregorian)
        shanghai.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Shanghai"))
        var tokyo = shanghai
        tokyo.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Tokyo"))
        let noon = try XCTUnwrap(shanghai.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 12)))
        let midnight = shanghai.startOfDay(for: noon)
        let tomorrow = try XCTUnwrap(shanghai.date(byAdding: .day, value: 1, to: midnight))
        let activity = HealthDay(date: midnight, activeKcal: 0, restingBPM: nil)
        XCTAssertEqual(activity.activity(on: noon, calendar: shanghai), 0)
        XCTAssertEqual(activity.activity(on: tomorrow.addingTimeInterval(-1), calendar: shanghai), 0)
        XCTAssertNil(activity.activity(on: tomorrow, calendar: shanghai))
        XCTAssertNil(activity.activity(on: midnight.addingTimeInterval(-1), calendar: shanghai))
        XCTAssertNil(activity.activity(on: noon, calendar: tokyo))
    }

    func testSevenDaySeriesKeepsDatesAndSeparateDenominatorsAcrossClockChange() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 11, hour: 15)))
        let today = calendar.startOfDay(for: now)
        let first = try XCTUnwrap(calendar.date(byAdding: .day, value: -7, to: today))
        let last = try XCTUnwrap(calendar.date(byAdding: .day, value: -1, to: today))
        let previous = HealthSummary.previousDays(
            before: now, activity: [first: 0, last: 400, today: 700],
            restingHeart: [first: 0, last: 61.25, today: 80], calendar: calendar
        )
        XCTAssertEqual(previous.count, 7)
        XCTAssertEqual(previous.map { calendar.component(.day, from: $0.date) }, [4, 5, 6, 7, 8, 9, 10])
        XCTAssertTrue(previous.allSatisfy { calendar.component(.hour, from: $0.date) == 0 })
        XCTAssertEqual(previous.first?.activeKcal, 0)
        XCTAssertNil(previous.first?.restingBPM)
        XCTAssertNil(previous[1].activeKcal)
        let snapshot = HealthSnapshot(previousDays: previous)
        XCTAssertTrue(snapshot.hasData)
        XCTAssertEqual(snapshot.activityAverage.count, 2)
        XCTAssertEqual(snapshot.activityAverage.value, 200)
        XCTAssertEqual(snapshot.restingAverage.count, 1)
        XCTAssertEqual(snapshot.restingAverage.value, 61.25)
    }
}
