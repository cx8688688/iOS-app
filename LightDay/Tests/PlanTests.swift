import XCTest
@testable import LightDay

final class PlanTests: XCTestCase {
    private let today = Day(Date(timeIntervalSince1970: 1_700_000_000))

    private func plan(sex: Sex = .male, age: Int = 30, height: Double = 180,
                      start: Double = 80, goal: Double = 78, weeks: Int = 8) -> WeightPlan {
        WeightPlan(sex: sex, age: age, height: height, startingKg: start, goalKg: goal,
                   weeks: weeks, activity: .sedentary)
    }

    func testVigorRestingFormulaAndNoDoubleCredit() throws {
        let initial = try XCTUnwrap(plan().estimate())
        XCTAssertEqual(initial.resting, 1780)
        XCTAssertEqual(initial.baseline, 2136)
        XCTAssertEqual(initial.adjustment, 275)
        XCTAssertEqual(initial.total, 1861)
        XCTAssertEqual(plan(sex: .female).estimate()?.resting, 1614)
        XCTAssertEqual(plan().estimate(activeKcal: 356)?.total, initial.total)
        XCTAssertEqual(plan().estimate(activeKcal: 400)?.extra, 44)
        XCTAssertEqual(plan().estimate(activeKcal: 400)?.total, 1905)
        for value in [Double.infinity, .nan, -1, 30_001] {
            XCTAssertEqual(plan().estimate(activeKcal: value), initial)
        }
    }

    func testSmallGapNotRaisedAndLargeGapIsLimited() throws {
        XCTAssertEqual(plan(goal: 79.9, weeks: 52).estimate()?.adjustment, 2)
        let budget = try XCTUnwrap(plan(goal: 74, weeks: 8).estimate())
        XCTAssertEqual(budget.adjustment, 320)
        XCTAssertTrue(budget.limited)
        XCTAssertGreaterThanOrEqual(budget.total, budget.resting)
        XCTAssertGreaterThanOrEqual(budget.total, 1500)
        XCTAssertNil(plan(sex: .female, age: 65, height: 150, start: 52, goal: 51).estimate())
    }

    func testUnsafeOrInvalidPlanHasNoReference() {
        let cases = [plan(age: 17), plan(age: 80), plan(height: .infinity), plan(goal: 80),
                     plan(start: .nan), plan(goal: 50, weeks: 52), plan(goal: 70, weeks: 2), plan(weeks: 0)]
        for invalid in cases {
            XCTAssertNotNil(invalid.validation)
            XCTAssertNil(invalid.estimate())
        }
    }

    func testReplacingOrPausingDoesNotRewriteHistory() throws {
        var diary = Diary()
        let yesterday = today.adding(-1)
        let tomorrow = today.adding(1)
        diary.setPlan(plan(), on: yesterday)
        diary.weigh(80, on: yesterday)
        let original = diary.reference(yesterday)
        diary.setPlan(plan(goal: 79), on: today)
        diary.setPlan(plan(goal: 79.5), on: today)
        XCTAssertEqual(diary.schedules.count, 2)
        XCTAssertEqual(diary.reference(yesterday), original)
        XCTAssertNotEqual(diary.reference(today), original)
        diary.setPlan(nil, on: tomorrow)
        XCTAssertNotNil(diary.reference(today))
        XCTAssertNil(diary.reference(tomorrow))
        XCTAssertNil(diary.reference(yesterday.adding(-1)))
        try diary.validated()
    }

    func testGoalReachedAndReviewDayPauseDeficit() {
        var diary = Diary()
        diary.weigh(74, on: today.adding(-1))
        diary.setPlan(plan(), on: today)
        XCTAssertEqual(diary.planState(today), .active)
        XCTAssertEqual(diary.planState(today.adding(55)), .active)
        XCTAssertEqual(diary.planState(today.adding(56)), .review)
        diary.weigh(77.9, on: today.adding(2))
        XCTAssertEqual(diary.planState(today.adding(3)), .reached)
        diary.weigh(78.6, on: today.adding(4))
        XCTAssertEqual(diary.planState(today.adding(4)), .reached)
        XCTAssertNil(diary.reference(today.adding(4)))
        XCTAssertNil(diary.reference(today.adding(2)))
        XCTAssertNotNil(diary.reference(today.adding(1)))
    }

    func testHabitSelectionAndCheckInRetry() {
        var diary = Diary()
        var chosen = plan()
        chosen.walkingDays = [today.weekday]
        diary.setPlan(chosen, on: today)
        XCTAssertTrue(diary.habits(today).contains(.walk))
        XCTAssertFalse(diary.habits(today.adding(1)).contains(.walk))
        diary.setChecked(true, habit: .walk, on: today)
        diary.setChecked(true, habit: .walk, on: today)
        XCTAssertEqual(diary.checks.count, 1)
        diary.setChecked(false, habit: .walk, on: today)
        XCTAssertTrue(diary.checks.isEmpty)
        diary.setChecked(true, habit: .walk, on: today.adding(1))
        XCTAssertTrue(diary.checks.isEmpty)
    }

    func testSameDayPlanChangesKeepCompletedHabits() throws {
        var diary = Diary()
        diary.setPlan(plan(), on: today)
        diary.setChecked(true, habit: .vegetables, on: today)
        diary.setPlan(nil, on: today)
        XCTAssertTrue(diary.habits(today).isEmpty)
        XCTAssertTrue(diary.checks.contains(HabitCheck(day: today, habit: .vegetables)))
        diary.setPlan(plan(), on: today)
        XCTAssertEqual(diary.checks.count, 1)
        try diary.validated()
    }
}
