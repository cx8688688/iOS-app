import XCTest

final class LightDayUITests: XCTestCase {
    @MainActor private func launch() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-LightDayUITests", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.buttons["plan.start"].waitForExistence(timeout: 8))
        return app
    }

    @MainActor private func tap(_ item: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        if !item.isHittable { app.swipeUp() }
        item.tap()
    }

    @MainActor func testSettingsShowsPoise() {
        let app = launch()
        tap(app.buttons["设置"], in: app)
        XCTAssertTrue(app.staticTexts["Poise"].waitForExistence(timeout: 5))
    }

    @MainActor func testNewUserCanSkipPlanAndNavigate() {
        let app = launch()
        let plan = app.buttons["plan.start"]
        let date = app.buttons["date.open"]
        XCTAssertTrue(plan.isHittable)
        XCTAssertTrue(date.waitForExistence(timeout: 5))
        XCTAssertLessThan(plan.frame.midY, date.frame.midY)
        XCTAssertTrue(app.buttons["body.open"].isHittable)
        XCTAssertTrue(app.buttons["mood.open"].isHittable)
        tap(app.buttons["plan.start"], in: app)
        XCTAssertTrue(app.navigationBars["制定减重计划"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["plan.eligible"].value as? String, "未确认")
        tap(app.navigationBars.buttons["取消"], in: app)
        tap(app.buttons["tab.趋势"], in: app)
        XCTAssertTrue(app.staticTexts["这段时间还没有体重记录"].waitForExistence(timeout: 5))
        tap(app.buttons["tab.计划"], in: app)
        XCTAssertTrue(app.buttons["plan.create"].waitForExistence(timeout: 5))
        tap(app.buttons["tab.今天"], in: app)
        XCTAssertTrue(app.buttons["plan.start"].waitForExistence(timeout: 5))
    }

    @MainActor func testMoodIsScopedToSelectedDayAndDeletionCanBeCancelled() {
        let app = launch()
        let mood = app.buttons["mood.open"]
        tap(mood, in: app)
        tap(app.buttons["mood.平静"], in: app)
        XCTAssertTrue(app.navigationBars["记录心情"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(mood.value as? String, "平静")
        tap(app.buttons["date.offset.1"], in: app)
        XCTAssertEqual(mood.value as? String, "未记录")
        tap(mood, in: app)
        tap(app.buttons["mood.愉快"], in: app)
        XCTAssertTrue(app.navigationBars["记录心情"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(mood.value as? String, "愉快")
        tap(app.buttons["date.offset.0"], in: app)
        XCTAssertEqual(mood.value as? String, "平静")
        tap(mood, in: app)
        tap(app.buttons["mood.delete"], in: app)
        tap(app.alerts.buttons["取消"], in: app)
        tap(app.buttons["mood.delete"], in: app)
        tap(app.alerts.buttons["删除"], in: app)
        XCTAssertTrue(app.navigationBars["记录心情"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(mood.value as? String, "未记录")
    }

    @MainActor func testBodyCheckNeedsNeitherPlanNorDevice() {
        let app = launch()
        let body = app.buttons["body.open"]
        tap(body, in: app)
        let save = app.buttons["body.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)
        tap(app.buttons["body.充沛"], in: app)
        tap(app.buttons["body.已恢复"], in: app)
        XCTAssertTrue(save.isEnabled)
        tap(save, in: app)
        XCTAssertTrue(app.navigationBars["身体评估"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(body.value as? String, "精力充沛")
        XCTAssertEqual(app.buttons["mood.open"].value as? String, "未记录")
        tap(body, in: app)
        XCTAssertTrue(app.buttons["body.已恢复"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["body.已恢复"].isSelected)
        tap(app.buttons["body.delete"], in: app)
        tap(app.alerts.buttons["删除"], in: app)
        XCTAssertTrue(app.navigationBars["身体评估"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(body.value as? String, "精力与体能年龄")
    }

    @MainActor func testManualCardioReferenceAndReopen() {
        let app = launch()
        let body = app.buttons["body.open"]
        tap(body, in: app)
        let reading = app.textFields["body.vo2"]
        tap(reading, in: app)
        reading.typeText("35")
        if app.buttons["完成"].exists && app.buttons["完成"].isHittable { app.buttons["完成"].tap() }
        let age = app.descendants(matching: .any).matching(identifier: "body.age").firstMatch
        tap(age, in: app)
        tap(app.buttons["30–39 岁"].firstMatch, in: app)
        let sex = app.descendants(matching: .any).matching(identifier: "body.sex").firstMatch
        tap(sex, in: app)
        tap(app.buttons["女"].firstMatch, in: app)
        let result = app.staticTexts["body.result"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        XCTAssertEqual(result.label, "接近 30–39 岁组均值")
        tap(app.buttons["body.save"], in: app)
        XCTAssertTrue(app.navigationBars["身体评估"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(body.value as? String, "心肺体能，接近 30–39 岁组均值")
        tap(body, in: app)
        XCTAssertTrue(reading.waitForExistence(timeout: 5))
        XCTAssertEqual(reading.value as? String, "35")
        XCTAssertTrue(result.waitForExistence(timeout: 5))
    }

    @MainActor func testHomeCreatesAndOpensTheCurrentPlan() {
        let app = launch()
        tap(app.buttons["plan.start"], in: app)
        let sex = app.descendants(matching: .any).matching(identifier: "plan.sex").firstMatch
        tap(sex, in: app)
        tap(app.buttons["男"].firstMatch, in: app)
        for (title, value) in [("年龄", "36"), ("身高", "182"), ("当前体重", "85"), ("目标体重", "80")] {
            let field = app.textFields[title]
            tap(field, in: app)
            field.typeText(value)
            XCTAssertEqual(field.value as? String, value)
        }
        let done = app.buttons["plan.keyboard.done"]
        if done.exists && done.isHittable { done.tap() }
        let eligibility = app.buttons["plan.eligible"]
        XCTAssertTrue(eligibility.waitForExistence(timeout: 5))
        XCTAssertEqual(eligibility.value as? String, "未确认")
        tap(eligibility, in: app)
        XCTAssertEqual(eligibility.value as? String, "已确认")
        let save = app.buttons["plan.save"]
        for _ in 0..<3 {
            if save.exists && save.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertTrue(save.isEnabled)
        tap(save, in: app)
        XCTAssertTrue(app.navigationBars["制定减重计划"].waitForNonExistence(timeout: 5))
        let summary = app.buttons["plan.overview"]
        XCTAssertTrue(summary.waitForExistence(timeout: 5))
        XCTAssertTrue(summary.label.contains("80.0"))
        XCTAssertTrue(summary.label.contains("85.0"))
        XCTAssertLessThan(summary.frame.midY, app.buttons["date.open"].frame.midY)
        tap(summary, in: app)
        XCTAssertTrue(app.staticTexts["plan.target"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["plan.target"].label, "80.0")
    }

    @MainActor func testSaveEditAndConfirmMealDeletion() {
        let app = launch()
        tap(app.buttons["tab.饮食"], in: app)
        tap(app.buttons["meal.add.breakfast"], in: app)
        let save = app.buttons["meal.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)
        let name = app.textFields["food.name"]
        tap(name, in: app)
        name.typeText("Oats")
        let kcal = app.textFields["food.kcal"]
        tap(kcal, in: app)
        kcal.typeText("180")
        tap(save, in: app)
        let breakfast = app.buttons["meal.breakfast"]
        tap(breakfast, in: app)
        XCTAssertTrue(kcal.waitForExistence(timeout: 5))
        XCTAssertEqual(kcal.value as? String, "180")
        tap(kcal, in: app)
        kcal.typeText(XCUIKeyboardKey.delete.rawValue + "5")
        tap(save, in: app)
        tap(breakfast, in: app)
        XCTAssertTrue(kcal.waitForExistence(timeout: 5))
        XCTAssertEqual(kcal.value as? String, "185")
        tap(app.buttons["meal.delete"], in: app)
        tap(app.alerts.buttons["取消"], in: app)
        tap(app.buttons["meal.delete"], in: app)
        tap(app.alerts.buttons["删除"], in: app)
        XCTAssertTrue(app.staticTexts["0 千卡"].waitForExistence(timeout: 5))
    }

    @MainActor func testFoodPickerReturnsToUnsavedMeal() {
        let app = launch()
        tap(app.buttons["tab.饮食"], in: app)
        tap(app.buttons["meal.add.breakfast"], in: app)
        tap(app.buttons["library.open"], in: app)
        tap(app.buttons["ingredient.米饭（熟）"], in: app)
        tap(app.buttons["library.add"], in: app)
        let energy = app.textFields["food.kcal"]
        XCTAssertTrue(energy.waitForExistence(timeout: 5))
        XCTAssertEqual(energy.value as? String, "116")
        tap(app.buttons["meal.save"], in: app)
        XCTAssertTrue(app.staticTexts["116 千卡"].firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor func testMenuStaysSeparateUntilLogged() {
        let app = launch()
        tap(app.buttons["tab.饮食"], in: app)
        tap(app.buttons["menu.open"], in: app)
        tap(app.buttons["menu.edit.breakfast"], in: app)
        tap(app.buttons["library.open"], in: app)
        tap(app.buttons["ingredient.米饭（熟）"], in: app)
        tap(app.buttons["library.add"], in: app)
        tap(app.buttons["meal.save"], in: app)
        tap(app.navigationBars["每周餐单"].buttons["关闭"], in: app)
        XCTAssertTrue(app.staticTexts["0 千卡"].waitForExistence(timeout: 5))
        tap(app.buttons["menu.use.breakfast"], in: app)
        XCTAssertTrue(app.navigationBars["核对今天这餐"].waitForExistence(timeout: 5))
        tap(app.buttons["meal.save"], in: app)
        XCTAssertTrue(app.staticTexts["116 千卡"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["menu.use.breakfast"].exists)
    }

    @MainActor func testWeightAndWaterFromEmptyDiary() {
        let app = launch()
        tap(app.buttons["weight.open"], in: app)
        let input = app.textFields["weight.input"]
        tap(input, in: app)
        input.typeText("70")
        tap(app.buttons["weight.save"], in: app)
        tap(app.buttons["weight.open"], in: app)
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        XCTAssertEqual(input.value as? String, "70.0")
        tap(app.navigationBars.buttons["取消"], in: app)
        tap(app.buttons["water.open"], in: app)
        let total = app.descendants(matching: .any)["water.total"]
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        XCTAssertEqual(total.value as? String, "0 毫升")
        tap(app.buttons["water.save"], in: app)
        tap(app.buttons["water.open"], in: app)
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        XCTAssertEqual(total.value as? String, "250 毫升")
        tap(app.buttons["water.delete"], in: app)
        tap(app.alerts.buttons["删除"], in: app)
        let empty = expectation(for: NSPredicate(format: "value == %@", "0 毫升"), evaluatedWith: total)
        wait(for: [empty], timeout: 5)
        XCTAssertFalse(app.buttons["water.delete"].exists)
    }

    @MainActor func testOfflineMealFromHomeGoesThroughAnEditableDraft() {
        let app = launch()
        tap(app.buttons["home.recognize"], in: app)
        let start = app.buttons["ai.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 6))
        XCTAssertFalse(start.isEnabled)
        tap(app.buttons["ai.example"], in: app)
        XCTAssertTrue(start.isEnabled)
        tap(start, in: app)
        let save = app.buttons["meal.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 6))
        XCTAssertTrue(save.label.contains("244"))
        XCTAssertTrue(app.staticTexts["核对估算"].waitForExistence(timeout: 5))
        tap(save, in: app)
        tap(app.buttons["tab.饮食"], in: app)
        XCTAssertTrue(app.staticTexts["244 千卡"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["已摄入 · 1 条记录"].exists)
    }

    @MainActor func testSmartPickerBackfillsOnlyTheSelectedDay() {
        let app = launch()
        tap(app.buttons["date.offset.1"], in: app)
        tap(app.buttons["home.recognize"], in: app)
        tap(app.buttons["ai.browse"], in: app)
        tap(app.buttons["ingredient.米饭（熟）"], in: app)
        tap(app.buttons["library.add"], in: app)
        let start = app.buttons["ai.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 6))
        XCTAssertTrue(start.isEnabled)
        tap(start, in: app)
        tap(app.buttons["meal.save"], in: app)
        tap(app.buttons["tab.饮食"], in: app)
        XCTAssertTrue(app.staticTexts["116 千卡"].firstMatch.waitForExistence(timeout: 5))
        tap(app.buttons["date.offset.0"], in: app)
        XCTAssertTrue(app.staticTexts["0 千卡"].waitForExistence(timeout: 5))
    }

    @MainActor func testAPISetupValidatesDraftAndCancelLeavesNoCredentials() {
        let app = launch()
        tap(app.buttons["设置"], in: app)
        XCTAssertTrue(app.staticTexts["settings.version"].waitForExistence(timeout: 5))
        tap(app.buttons["settings.ai"], in: app)
        XCTAssertTrue(app.buttons["api.example.qwen"].waitForExistence(timeout: 8))
        tap(app.buttons["api.example.deepseek"], in: app)
        let model = app.textFields["api.model.text"]
        XCTAssertTrue(model.waitForExistence(timeout: 8))
        XCTAssertEqual(model.value as? String, "deepseek-flash")
        let key = app.secureTextFields["api.key"]
        XCTAssertTrue(key.waitForExistence(timeout: 5))
        XCTAssertTrue(key.isEnabled)
        let save = app.buttons["api.save"]
        XCTAssertFalse(save.isEnabled)
        tap(key, in: app)
        key.typeText("sample")
        XCTAssertTrue(save.isEnabled)
        let quick = app.buttons["api.keyboard.tests"]
        if quick.exists && quick.isHittable { quick.tap() }
        let text = app.buttons["api.test.text"]
        let photo = app.buttons["api.test.photo"]
        for _ in 0..<3 {
            if photo.exists && photo.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        XCTAssertTrue(text.isEnabled)
        XCTAssertTrue(photo.waitForExistence(timeout: 5))
        XCTAssertTrue(photo.isEnabled)
        // Never press either service button or the save button in a UI test.
        tap(app.navigationBars["识别设置"].buttons["取消"], in: app)
        tap(app.buttons["settings.ai"], in: app)
        XCTAssertTrue(key.waitForExistence(timeout: 5))
        XCTAssertFalse(key.isEnabled)
        XCTAssertFalse(save.isEnabled)
    }

    @MainActor func testRepeatPreviousBreakfastIsOptionalAndSavedOnlyOnce() {
        let app = launch()
        tap(app.buttons["date.offset.1"], in: app)
        tap(app.buttons["tab.饮食"], in: app)
        tap(app.buttons["meal.add.breakfast"], in: app)
        tap(app.buttons["library.open"], in: app)
        tap(app.buttons["ingredient.米饭（熟）"], in: app)
        tap(app.buttons["library.add"], in: app)
        tap(app.buttons["meal.save"], in: app)
        XCTAssertTrue(app.staticTexts["116 千卡"].firstMatch.waitForExistence(timeout: 5))
        tap(app.buttons["date.offset.0"], in: app)
        let repeatMeal = app.buttons["meal.repeat.breakfast"]
        tap(repeatMeal, in: app)
        let sheet = app.navigationBars["核对上次餐食"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        tap(sheet.buttons["取消"], in: app)
        XCTAssertTrue(app.staticTexts["0 千卡"].waitForExistence(timeout: 5))
        tap(repeatMeal, in: app)
        tap(app.buttons["meal.save"], in: app)
        XCTAssertTrue(app.staticTexts["已摄入 · 1 条记录"].waitForExistence(timeout: 5))
        XCTAssertFalse(repeatMeal.exists)
        tap(app.buttons["date.offset.1"], in: app)
        XCTAssertTrue(app.staticTexts["116 千卡"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(repeatMeal.exists)
    }
}
