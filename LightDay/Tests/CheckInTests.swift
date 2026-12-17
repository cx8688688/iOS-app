import XCTest
@testable import LightDay

final class CheckInTests: XCTestCase {
    private let day = Day(Date(timeIntervalSince1970: 1_700_000_000))

    private func plan() -> WeightPlan {
        WeightPlan(sex: .male, age: 36, height: 182, startingKg: 85, goalKg: 80, weeks: 12, activity: .light)
    }

    func testPlanUsesOnlyCurrentCycleAndRespectsHistory() throws {
        var diary = Diary()
        let yesterday = day.adding(-1)
        XCTAssertNil(PlanProgress(diary, on: day))
        diary.weigh(70, on: yesterday)
        diary.setPlan(plan(), on: day)
        diary.weigh(82.5, on: day.adding(1))
        XCTAssertNil(PlanProgress(diary, on: yesterday))
        let first = try XCTUnwrap(PlanProgress(diary, on: day))
        XCTAssertEqual(first.dayNumber, 1)
        XCTAssertEqual(first.current, 85)
        XCTAssertNil(first.latest)
        XCTAssertEqual(first.percent, 0)
        let next = try XCTUnwrap(PlanProgress(diary, on: day.adding(1)))
        XCTAssertEqual(next.percent, 50)
        XCTAssertEqual(next.latest?.day, day.adding(1))
        XCTAssertEqual(next.dayNumber, 2)
        XCTAssertEqual(next.schedule.reviewDay, day.adding(84))
        XCTAssertEqual(PlanProgress(diary, on: day.adding(84))?.state, .review)
        diary.setPlan(nil, on: day.adding(2))
        XCTAssertNil(PlanProgress(diary, on: day.adding(2)))
        XCTAssertEqual(PlanProgress(diary, on: day.adding(1))?.percent, 50)
    }

    func testDeletingOnlyCycleWeightShowsStartingPointWithoutPresentingItAsMeasured() throws {
        var diary = Diary()
        diary.weigh(92, on: day.adding(-1))
        diary.setPlan(plan(), on: day)
        diary.weigh(85, on: day)
        XCTAssertNotNil(PlanProgress(diary, on: day)?.latest)
        diary.weigh(nil, on: day)
        let progress = try XCTUnwrap(PlanProgress(diary, on: day))
        XCTAssertNil(progress.latest)
        XCTAssertEqual(progress.current, 85)
        XCTAssertEqual(progress.percent, 0)
        XCTAssertEqual(diary.latest(through: day)?.kg, 92)
    }

    func testGoalProgressBoundsAndRebound() {
        var diary = Diary()
        diary.setPlan(plan(), on: day)
        diary.weigh(87, on: day)
        XCTAssertEqual(PlanProgress(diary, on: day)?.fraction, 0)
        diary.weigh(80.01, on: day)
        XCTAssertEqual(PlanProgress(diary, on: day)?.percent, 99)
        diary.weigh(80, on: day)
        diary.weigh(82, on: day.adding(1))
        let result = PlanProgress(diary, on: day.adding(1))
        XCTAssertEqual(result?.current, 82)
        XCTAssertEqual(result?.state, .reached)
        XCTAssertEqual(result?.percent, 100)
        XCTAssertNil(diary.reference(day.adding(1)))
    }

    func testCheckInsAreIndependentAndRetryDoesNotDuplicate() throws {
        var diary = Diary()
        let previous = day.adding(-1)
        XCTAssertFalse(diary.hasEntry(day))
        diary.setMood(.calm, on: previous)
        diary.setMood(.low, on: day)
        for _ in 0..<2 {
            diary.setMood(.happy, on: day)
            diary.setBodyCheck(BodyCheck(day: day, energy: .high))
        }
        try diary.validated()
        XCTAssertEqual(diary.mood(day), .happy)
        XCTAssertEqual(diary.mood(previous), .calm)
        XCTAssertTrue(diary.hasEntry(day))
        diary.setMood(nil, on: day)
        XCTAssertTrue(diary.hasEntry(day))
        XCTAssertEqual(diary.bodyCheck(day)?.energy, .high)
        diary.setBodyCheck(BodyCheck(day: day, recovery: .partial))
        XCTAssertNil(diary.bodyCheck(day)?.energy)
        XCTAssertEqual(diary.bodyCheck(day)?.recovery, .partial)
        diary.removeBodyCheck(day)
        XCTAssertFalse(diary.hasEntry(day))
        XCTAssertTrue(diary.hasEntry(previous))
        diary.setMood(nil, on: previous)
        XCTAssertEqual(diary, Diary())
    }

    func testBuild18DiaryGainsOptionalFieldsAndRollsBackFailedEdit() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let file = DiaryFile(url: url)
        var original = Diary()
        original.setPlan(plan(), on: day)
        original.weigh(85, on: day)
        original.log(Drink(day: day, ml: 250))
        var old = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(original)) as? [String: Any])
        old.removeValue(forKey: "moods")
        old.removeValue(forKey: "bodyChecks")
        try JSONSerialization.data(withJSONObject: old).write(to: url)
        var draft = try await file.loadInBackground()
        XCTAssertEqual(draft, original)
        draft.setMood(.veryLow, on: day)
        let cardio = CardioReading(vo2Max: 39.95, group: .thirties, sex: .male)
        draft.setBodyCheck(BodyCheck(day: day, energy: .low, recovery: .tired, cardio: cardio))
        let saved = try await file.saveInBackground(draft)
        let restored = try await file.loadInBackground()
        XCTAssertEqual(restored, saved)
        XCTAssertEqual(restored.water(day), 250)
        XCTAssertEqual(restored.reference(day), original.reference(day))
        XCTAssertEqual(restored.mood(day), .veryLow)
        XCTAssertEqual(restored.bodyCheck(day)?.cardio, cardio)
        draft.setBodyCheck(BodyCheck(day: day))
        XCTAssertThrowsError(try file.saving(draft))
        XCTAssertEqual(try file.load(), saved)
        draft.removeBodyCheck(day)
        draft.setMood(nil, on: day)
        XCTAssertEqual(draft, original)
    }

    func testDuplicateCheckInsInStoredDiaryAreRejected() throws {
        var diary = Diary()
        diary.setMood(.delighted, on: day)
        diary.setBodyCheck(BodyCheck(day: day, recovery: .rested))
        for field in ["moods", "bodyChecks"] {
            var raw = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(diary)) as? [String: Any])
            let values = try XCTUnwrap(raw[field] as? [Any])
            raw[field] = values + values
            let decoded = try JSONDecoder().decode(Diary.self, from: JSONSerialization.data(withJSONObject: raw))
            XCTAssertThrowsError(try decoded.validated())
        }
    }

    func testCardioMeansAndTies() {
        let groups: [CardioAgeGroup] = [.twenties, .thirties, .forties, .fifties]
        for sex in Sex.allCases {
            let means = sex == .female ? [37.1, 34.7, 32.0, 30.3] : [42.6, 41.2, 38.7, 35.9]
            for (group, expected) in zip(groups, means) {
                XCTAssertEqual(group.mean(for: sex), expected)
                let reading = CardioReading(vo2Max: expected, group: .forties, sex: sex)
                XCTAssertEqual(reading.comparison, .closest(group))
            }
        }
        XCTAssertEqual(CardioReading(vo2Max: 39.95, group: .twenties, sex: .male).comparison, .between(.thirties, .forties))
        XCTAssertEqual(CardioReading(vo2Max: 31.15, group: .thirties, sex: .female).comparison, .between(.forties, .fifties))
        XCTAssertEqual(CardioReading(vo2Max: 39.94, group: .twenties, sex: .male).comparison, .closest(.forties))
        XCTAssertEqual(CardioReading(vo2Max: 39.96, group: .twenties, sex: .male).comparison, .closest(.thirties))
    }

    func testNoExtrapolationOrInferredAge() {
        XCTAssertEqual(CardioReading(vo2Max: 49, group: .fifties, sex: .male).comparison, .above)
        XCTAssertEqual(CardioReading(vo2Max: 29, group: .thirties, sex: .female).comparison, .below)
        let outside = CardioReading(vo2Max: 37, group: .outside, sex: nil)
        XCTAssertTrue(outside.valid)
        XCTAssertEqual(outside.comparison, .unavailable)
        XCTAssertFalse(CardioReading(vo2Max: 37, group: .thirties, sex: nil).valid)
        XCTAssertFalse(CardioReading(vo2Max: 37, group: .outside, sex: .female).valid)
        XCTAssertNil(BodyCheck(day: day, energy: .high, recovery: .rested).cardio)
        for invalid in [Double.nan, .infinity, -1, 0, 0.001, 34.567, 101, 3600] {
            let reading = CardioReading(vo2Max: invalid, group: .forties, sex: .male)
            XCTAssertEqual(reading.comparison, .unavailable)
            XCTAssertFalse(BodyCheck(day: day, cardio: reading).valid)
        }
    }
}
