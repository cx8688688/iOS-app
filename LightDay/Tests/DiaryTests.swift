import XCTest
@testable import LightDay

final class DiaryTests: XCTestCase {
    private let today = Day(Date(timeIntervalSince1970: 1_730_017_000))

    private func meal(on day: Day, kcal: Double = 300) -> Meal {
        Meal(day: day, minute: 755, type: .lunch,
             foods: [Food(name: "米饭", portion: "一碗", kcal: kcal)])
    }

    func testDayArithmeticAtLeapDayAndNewYear() throws {
        let formatter = DateFormatter()
        formatter.calendar = Day.calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        let leap = Day(try XCTUnwrap(formatter.date(from: "2024-02-28 23:58")))
        XCTAssertEqual(leap.adding(1).iso, "2024-02-29")
        XCTAssertEqual(leap.adding(2).iso, "2024-03-01")
        XCTAssertEqual(leap.distance(to: leap.adding(14)), 14)
        let start = Day(try XCTUnwrap(formatter.date(from: "2024-01-01 00:05")))
        XCTAssertEqual(start.weekday, 0)
        XCTAssertEqual(start.adding(-1).weekday, 6)
        XCTAssertEqual(start.trailing(7).first?.iso, "2023-12-26")
    }

    func testDayRecordsLocalDateAtMomentOfCapture() throws {
        var east = Day.calendar
        var west = Day.calendar
        east.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 8 * 3600))
        west.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: -7 * 3600))
        let instant = Date(timeIntervalSince1970: 0)
        XCTAssertEqual(Day(instant, calendar: east).iso, "1970-01-01")
        XCTAssertEqual(Day(instant, calendar: west).iso, "1969-12-31")
    }

    func testThreeDifferentRecordsRetryWithoutDoubling() throws {
        let file = DiaryFile(url: nil)
        let lunch = meal(on: today)
        let cup = Drink(day: today, ml: 250)
        var current = Diary()
        for _ in 0...1 {
            current = try file.saving(current) {
                $0.set(lunch)
                $0.weigh(74.5, on: self.today)
                $0.log(cup)
            }
        }
        XCTAssertEqual(current.water(today), 250)
        XCTAssertEqual(current.meals.count, 1)
        XCTAssertEqual(current.weights.count, 1)
        current.weigh(74.7, on: today)
        XCTAssertEqual(current.weights.count, 1)
        XCTAssertEqual(current.weight(today), 74.7)
        current.removeDrink(cup.id)
        current.removeMeal(lunch.id)
        current.weigh(nil, on: today)
        XCTAssertFalse(current.hasEntry(today))
    }

    func testBackfillEditAndMoveToAnotherDate() {
        var diary = Diary()
        let yesterday = today.adding(-1)
        var entry = meal(on: yesterday)
        diary.set(entry)
        diary.set(meal(on: today, kcal: 100.1))
        XCTAssertEqual(Nutrients(diary.entries(today)).kcal, 100)
        entry.day = today
        entry.foods[0].kcal = 400.45
        diary.set(entry)
        XCTAssertEqual(Nutrients(diary.entries(today)).kcal, 501)
        XCTAssertEqual(diary.entries(yesterday), [])
        XCTAssertEqual(diary.meals.count, 2)
    }

    func testMissingRecordsAndUnknownNutrientsAreNotZero() {
        var diary = Diary()
        diary.weigh(76, on: today)
        diary.weigh(78, on: today.adding(-6))
        diary.weigh(99, on: today.adding(-7))
        diary.set(meal(on: today.adding(-3), kcal: 500))
        diary.set(meal(on: today, kcal: 0))
        let trends = Trends(diary, through: today, count: 7)
        XCTAssertEqual(trends.meanWeight, 77)
        XCTAssertEqual(trends.weightChange, -2)
        XCTAssertEqual(trends.meanIntake, 250)
        XCTAssertEqual(trends.mealDays.count, 2)
        XCTAssertNil(trends.days[1].kcal)
        XCTAssertNil(Trends(diary, through: today, count: 1).weightChange)
        XCTAssertNil(Trends(Diary(), through: today, count: 7).meanIntake)
        var food = meal(on: today)
        XCTAssertNil(Nutrients([food]).amount(\.protein))
        food.foods[0].protein = 0
        XCTAssertEqual(Nutrients([food]).amount(\.protein), 0)
        XCTAssertTrue(Nutrients([food]).partial)
    }

    func testFoodRowsRejectInvalidNumbersAndSupportDecimalComma() {
        var row = FoodRow()
        row.name = "  鸡蛋  "
        row.kcal = "72,6"
        XCTAssertEqual(row.food?.kcal, 72.6)
        XCTAssertEqual(row.food?.name, "鸡蛋")
        for invalid in ["1.2.1", "-10", "nan", "1e3", "2001", "∞"] {
            row.fat = invalid
            XCTAssertNil(row.food)
        }
        row.fat = ""
        row.kcal = ""
        XCTAssertNil(row.food)
        row.kcal = "0"
        XCTAssertNotNil(row.food)
    }

    func testWeeklyAveragesUseTwoSeparateSevenDayWindows() {
        var diary = Diary()
        for (offset, kg) in [(-14, 100.0), (-13, 80), (-7, 78), (-6, 77), (1, 70)] {
            diary.weigh(kg, on: today.adding(offset))
        }
        XCTAssertNil(Trends(diary, through: today, count: 30).weeklyChange)
        diary.weigh(78, on: today)
        for count in [7, 30, 90] {
            let stats = Trends(diary, through: today, count: count)
            XCTAssertEqual(stats.recentWeek, [77, 78])
            XCTAssertEqual(stats.previousWeek, [80, 78])
            XCTAssertEqual(stats.weeklyChange, -1.5)
        }
        diary.weigh(nil, on: today.adding(-7))
        XCTAssertNil(Trends(diary, through: today, count: 7).weeklyChange)
    }

    func testChangingTextDoesNotRoundSavedNutrients() {
        let value = Food(name: "鸡蛋", portion: "100 克", kcal: 139.125, protein: 13.165, fat: 8.65)
        var row = FoodRow(value)
        XCTAssertEqual(row.food, value)
        row.name = "鸡蛋一份"
        XCTAssertEqual(row.food?.kcal, value.kcal)
        XCTAssertEqual(row.food?.protein, value.protein)
        row.protein = ""
        XCTAssertNil(row.food?.protein)
    }

    func testFoodLibraryScalesOnlyAvailableValues() throws {
        XCTAssertEqual(Set(Ingredient.library.map(\.id)).count, Ingredient.library.count)
        for item in Ingredient.library {
            let food = try XCTUnwrap(item.food(grams: 100))
            XCTAssertTrue(food.valid)
            XCTAssertEqual(item.kcal, food.kcal)
        }
        let egg = try XCTUnwrap(Ingredient.library.first { $0.name == "鸡蛋" }?.food(grams: 50))
        XCTAssertEqual(egg.kcal, 69.5)
        XCTAssertEqual(egg.protein, 6.6)
        XCTAssertNil(Ingredient.library.first?.food(grams: 0))
        XCTAssertNil(Ingredient.library.first?.food(grams: 180)?.protein)
    }

    func testScaleResetsFromOriginalRetainsUnknownsAndIdentity() {
        let original = Food(name: "鸡蛋", portion: "一份", kcal: 139, protein: 13.1, fat: 8.6)
        var row = FoodRow(original)
        XCTAssertEqual(row.currentScale, 1)
        row.scale(2)
        XCTAssertEqual(row.food?.kcal, 278)
        XCTAssertEqual(row.currentScale, 2)
        row.scale(0.75)
        XCTAssertEqual(row.food?.kcal, 104.25)
        XCTAssertEqual(row.currentScale, 0.75)
        row.scale(0.5)
        XCTAssertEqual(row.food?.kcal, 69.5)
        XCTAssertEqual(row.food?.protein, 6.55)
        XCTAssertNil(row.food?.carbs)
        row.scale(10)
        XCTAssertEqual(row.food?.kcal, 69.5)
        row.kcal = "80"
        XCTAssertNil(row.currentScale)
        row.scale(1)
        XCTAssertEqual(row.food, original)
        XCTAssertEqual(row.currentScale, 1)
    }

    func testNextMealTypePrioritizesUnloggedSuggestedAndMainMeals() throws {
        var diary = Diary()
        let formatter = DateFormatter()
        formatter.calendar = Day.calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        let noon = try XCTUnwrap(formatter.date(from: "2026-12-31 12:30"))
        let day = Day(noon)
        let yesterday = day.adding(-1)
        XCTAssertEqual(diary.nextMealType(on: day, now: noon), .lunch)
        XCTAssertEqual(diary.nextMealType(on: yesterday, now: noon), .breakfast)
        diary.set(Meal(day: day, minute: 750, type: .lunch, foods: [Food(name: "米饭", portion: "100克", kcal: 116)]))
        XCTAssertEqual(diary.nextMealType(on: day, now: noon), .breakfast)
        diary.set(Meal(day: day, minute: 480, type: .breakfast, foods: [Food(name: "鸡蛋", portion: "1个", kcal: 70)]))
        XCTAssertEqual(diary.nextMealType(on: day, now: noon), .dinner)
        diary.set(Meal(day: day, minute: 1080, type: .dinner, foods: [Food(name: "鸡胸肉", portion: "150克", kcal: 177)]))
        XCTAssertEqual(diary.nextMealType(on: day, now: noon), .snack)
    }

    func testAtomicSaveRollbackAndReadBack() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let file = DiaryFile(url: url)
        let empty = try file.load()
        let initial = try file.saving(empty) { $0.set(self.meal(on: self.today)) }
        XCTAssertEqual(try file.load(), initial)
        XCTAssertThrowsError(try file.saving(initial) { $0.weigh(.nan, on: self.today) })
        XCTAssertThrowsError(try file.saving(initial) { $0.set(self.meal(on: self.today, kcal: -10)) })
        XCTAssertEqual(try file.load(), initial)
        let failing = DiaryFile(url: url.appendingPathComponent("invalid"))
        XCTAssertThrowsError(try failing.saving(initial) { $0.weigh(78, on: self.today) })
        XCTAssertNil(initial.weight(today))
        XCTAssertEqual(try file.load(), initial)
    }

    func testBackgroundCommitAndFailureKeepLastKnownState() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let file = DiaryFile(url: url)
        var draft = try await file.loadInBackground()
        draft.set(meal(on: today))
        let saved = try await file.saveInBackground(draft)
        XCTAssertEqual(draft, saved)
        draft.weigh(999, on: today)
        do {
            _ = try await file.saveInBackground(draft)
            XCTFail("无效的体重不应写入")
        } catch is InputError {}
        let restored = try await file.loadInBackground()
        XCTAssertEqual(restored, saved)
        XCTAssertEqual(draft.weight(today), 999)
        draft.weigh(70, on: today)
        let retried = try await file.saveInBackground(draft)
        XCTAssertEqual(retried.meals.count, 1)
        XCTAssertEqual(retried.weight(today), 70)
    }

    func testDamagedAndUnknownVersionsCannotBeSilentlyReset() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let file = DiaryFile(url: url)
        let invalid = Data("broken".utf8)
        try invalid.write(to: url)
        XCTAssertThrowsError(try file.load())
        XCTAssertEqual(try Data(contentsOf: url), invalid)
        var body = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(Diary())) as? [String: Any])
        body["version"] = 99
        try JSONSerialization.data(withJSONObject: body).write(to: url)
        XCTAssertThrowsError(try file.load())
    }
}
