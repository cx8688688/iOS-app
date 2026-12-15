import XCTest

final class PreviewScreenshotUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15))
        return app
    }

    @MainActor
    func testCaptureMainTabScreenshots() {
        let app = launch()
        for (title, name) in [("主页", "01-home"), ("计划", "02-plan"), ("记录", "03-records"), ("自己", "04-profile")] {
            tap(app.tabBars.firstMatch.buttons[title])
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5))
            capture(name: name)
        }
    }

    @MainActor
    func testReviewWeeklyPlanAndCancelBeforeSending() {
        let app = launch()
        tap(app.tabBars.firstMatch.buttons["计划"])
        tap(app.buttons["plan.add"])
        tap(app.buttons["让 AI 帮我排一周训练"])
        XCTAssertTrue(app.navigationBars["AI 周计划"].waitForExistence(timeout: 5))
        capture(name: "05-week")
        tap(app.buttons["生成一周训练计划"])
        XCTAssertTrue(app.navigationBars["发送前确认"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["检查 AI 设置"].exists)
        capture(name: "06-review")
        tap(app.buttons["取消"])
        XCTAssertTrue(app.navigationBars["AI 周计划"].waitForExistence(timeout: 5))
        tap(app.buttons["关闭"])
        XCTAssertTrue(app.buttons["plan.add"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testTemplateInputRequiresConfirmationToDiscard() throws {
        let app = launch()
        tap(app.tabBars.firstMatch.buttons["计划"])
        tap(app.buttons["plan.add"])
        tap(app.buttons["语音 / 文字让 AI 做模板"])
        let generate = app.buttons["AI 生成模板"]
        XCTAssertTrue(generate.waitForExistence(timeout: 5))
        XCTAssertFalse(generate.isEnabled)
        tap(app.buttons["填入示例"])
        let filled = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "enabled == true"), object: generate
        )
        XCTAssertEqual(XCTWaiter.wait(for: [filled], timeout: 8), .completed, "填入示例后应允许生成模板")
        let editor = app.textViews.firstMatch
        let original = try XCTUnwrap(editor.value as? String)
        XCTAssertFalse(original.isEmpty)
        let close = app.navigationBars["AI 制作训练模板"].buttons["关闭"]
        tap(close)
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5), "已有草稿时关闭应弹出确认")
        tap(app.alerts.buttons["继续编辑"])
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, original)
        XCTAssertTrue(generate.isEnabled)
        tap(close)
        tap(app.alerts.buttons["放弃并关闭"])
        XCTAssertTrue(app.buttons["plan.add"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testMealCaptureOffersPhotosAndRejectsEmptyManualMeal() {
        let app = launch()
        tap(app.buttons["home.meal"])
        XCTAssertTrue(app.navigationBars["记一餐"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["photo.camera"].exists)
        XCTAssertTrue(app.buttons["photo.library"].exists)
        let estimate = app.buttons["估算这餐热量"]
        XCTAssertTrue(estimate.exists)
        XCTAssertFalse(estimate.isEnabled)
        capture(name: "07-meal")
        tap(app.segmentedControls.buttons["手动填写"])
        let save = app.buttons["meal.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)
        tap(app.buttons["关闭"])
        XCTAssertTrue(app.buttons["home.meal"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testLocalReportOpensWithoutConnectingToHealthOrAI() {
        let app = launch()
        tap(app.buttons["home.assessment"])
        XCTAssertTrue(app.navigationBars["今日状态"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["苹果健康与本周训练"].exists)
        capture(name: "08-health")
        tap(app.buttons["完成"])
        XCTAssertTrue(app.buttons["home.assessment"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let ready = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND hittable == true"), object: element
        )
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed, file: file, line: line)
        element.tap()
    }

    @MainActor
    private func capture(name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
