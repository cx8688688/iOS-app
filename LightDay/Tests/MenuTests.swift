import XCTest
@testable import LightDay

final class MenuTests: XCTestCase {
    private let day = Day(Date(timeIntervalSince1970: 1_730_017_000))

    private func recipe(weekday: Int? = nil) -> MenuEntry {
        let rice = Food(name: "米饭", portion: "100 克", kcal: 116)
        let egg = Food(name: "鸡蛋", portion: "1 个", kcal: 70, protein: 6.5)
        let meal = Meal(day: day, minute: 480, type: .breakfast, foods: [rice, egg], note: "家常")
        return MenuEntry(weekday: weekday ?? day.weekday, recipe: meal)
    }

    func testScheduledFoodIsNotConsumption() throws {
        let entry = recipe()
        let result = try DiaryFile(url: nil).saving(Diary()) {
            $0.scheduleMeal(entry)
            $0.scheduleMeal(entry)
        }
        XCTAssertEqual(result.weeklyMenu.count, 1)
        XCTAssertEqual(result.menuEntry(.breakfast, weekday: day.weekday), entry)
        XCTAssertNil(result.menuEntry(.breakfast, weekday: day.adding(1).weekday))
        XCTAssertNil(result.menuEntry(.lunch, weekday: day.weekday))
        XCTAssertEqual(Nutrients(result.entries(day)).kcal, 0)
        XCTAssertFalse(result.hasEntry(day))
        XCTAssertNil(Trends(result, through: day, count: 7).meanIntake)
    }

    func testReviewCreatesIndependentDraftAndProtectsHistory() throws {
        let entry = recipe()
        let file = DiaryFile(url: nil)
        var log = try file.saving(Diary()) { $0.scheduleMeal(entry) }
        var draft = entry.draft(on: day)
        XCTAssertNotEqual(draft.id, entry.id)
        XCTAssertNotEqual(draft.foods.first?.id, entry.recipe.foods.first?.id)
        XCTAssertEqual(draft.menuID, entry.id)
        draft.foods[0].kcal = 58
        log = try file.saving(log) { $0.set(draft) }
        log = try file.saving(log) { $0.set(draft) }
        XCTAssertEqual(log.meals.count, 1)
        XCTAssertEqual(log.weeklyMenu.first?.recipe.kcal, 186)
        XCTAssertThrowsError(try file.saving(log) { $0.set(entry.draft(on: self.day)) })
        let next = day.adding(7)
        log = try file.saving(log) { $0.set(entry.draft(on: next)) }
        log = try file.saving(log) { $0.unscheduleMeal(entry.id) }
        XCTAssertTrue(log.weeklyMenu.isEmpty)
        XCTAssertEqual(Nutrients(log.entries(day)).kcal, 128)
        XCTAssertEqual(Nutrients(log.entries(next)).kcal, 186)
        XCTAssertEqual(log.meals.count, 2)
    }

    func testInvalidWeekdayAndStaleChangesAreRejected() throws {
        let file = DiaryFile(url: nil)
        let first = recipe()
        let next = recipe()
        XCTAssertThrowsError(try file.saving(Diary()) { $0.scheduleMeal(self.recipe(weekday: 7)) })
        let replaced = try file.saving(Diary()) {
            $0.scheduleMeal(first)
            $0.scheduleMeal(next)
            $0.unscheduleMeal(first.id)
        }
        XCTAssertEqual(replaced.weeklyMenu, [next])
        let data = try JSONEncoder().encode(replaced)
        XCTAssertEqual(try JSONDecoder().decode(Diary.self, from: data), replaced)
    }

    func testV1DiaryWithoutMenuIsReadable() throws {
        var log = Diary()
        log.set(recipe().recipe)
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(log)) as? [String: Any])
        legacy.removeValue(forKey: "menu")
        let copy = try JSONDecoder().decode(Diary.self, from: JSONSerialization.data(withJSONObject: legacy))
        XCTAssertEqual(copy.meals.first?.kcal, 186)
        XCTAssertTrue(copy.weeklyMenu.isEmpty)
        try copy.validated()
    }
}
