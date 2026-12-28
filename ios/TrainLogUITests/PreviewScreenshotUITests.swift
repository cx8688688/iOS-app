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
        waitForHome(app)
        return app
    }

    @MainActor
    private func waitForHome(_ app: XCUIApplication) {
        guard app.buttons["home.meal"].waitForExistence(timeout: 25) else {
            capture(name: "00-startup")
            let loading = app.staticTexts["正在打开本机记录…"].exists
            let failed = app.staticTexts["无法打开本机记录"].exists
            XCTFail("未能进入首页。正在加载 \(loading)，存储错误 \(failed)，弹窗 \(app.alerts.count)")
            return
        }
    }

    @MainActor
    private func tab(_ title: String, in app: XCUIApplication) -> XCUIElement {
        let buttons = app.buttons.matching(identifier: title)
        if buttons.count == 1 { return buttons.firstMatch }
        let matches = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ OR identifier == %@", title, title))
            .allElementsBoundByIndex.filter { $0.isHittable }
        return matches.max(by: { $0.frame.midY < $1.frame.midY }) ?? buttons.firstMatch
    }

    @MainActor
    func testCaptureMainTabScreenshots() {
        let app = launch()
        for (title, name) in [("主页", "01-home"), ("计划", "02-plan"), ("记录", "03-records"), ("自己", "04-profile")] {
            if title != "主页" { tap(tab(title, in: app)) }
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5))
            if title == "主页", app.frame.width >= 390, app.frame.height >= 844 {
                let tabTop = tab(title, in: app).frame.minY
                for name in ["wellbeing.mind", "wellbeing.fitness"] {
                    let shortcut = app.buttons[name]
                    XCTAssertTrue(shortcut.waitForExistence(timeout: 5))
                    XCTAssertTrue(shortcut.isHittable)
                    XCTAssertLessThan(shortcut.frame.maxY, tabTop, "首页身心卡片应在底栏上方完整显示")
                }
            }
            capture(name: name)
        }
    }

    @MainActor
    func testReviewWeeklyPlanAndCancelBeforeSending() {
        let app = launch()
        tap(tab("计划", in: app))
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
        tap(tab("计划", in: app))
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
        XCTAssertTrue(app.textFields["食物名称"].exists)
        XCTAssertFalse(save.isEnabled)
        tap(app.segmentedControls.buttons["拍照 / 文字"])
        XCTAssertTrue(app.buttons["photo.library"].waitForExistence(timeout: 5))
        XCTAssertFalse(estimate.isEnabled)
        tap(app.segmentedControls.buttons["手动填写"])
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)
        tap(app.segmentedControls.buttons["拍照 / 文字"])
        let description = app.descendants(matching: .any)["meal.description"]
        tap(description)
        description.typeText("100 g rice")
        reveal(estimate, in: app)
        tap(estimate)
        XCTAssertTrue(app.navigationBars["发送前确认"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["100 g rice"].exists)
        tap(app.buttons["取消"])
        XCTAssertTrue(app.navigationBars["记一餐"].waitForExistence(timeout: 5))
        XCTAssertEqual(description.value as? String, "100 g rice")
        tap(app.navigationBars["记一餐"].buttons["关闭"])
        tap(app.alerts.buttons["放弃并关闭"])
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

    #if targetEnvironment(simulator)
    @MainActor
    func testAIEngineSwitchAndUnsavedProbeControlsNeverSendAutomatically() throws {
        let app = launch()
        tap(tab("自己", in: app))
        let entry = app.buttons["profile.ai"]
        reveal(entry, in: app)
        tap(entry)
        XCTAssertTrue(app.navigationBars["AI 引擎设置"].waitForExistence(timeout: 6))
        tap(app.segmentedControls.buttons["Apple 智能 · 本机"])
        let recheck = app.buttons["ai.recheck"]
        let ready = NSPredicate(format: "exists == true AND enabled == true")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: ready, object: recheck)], timeout: 45), .completed)
        tap(recheck)
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: ready, object: recheck)], timeout: 45), .completed)
        XCTAssertTrue(app.buttons["ai.test.text"].exists)
        XCTAssertTrue(app.buttons["ai.test.vision"].exists)
        XCTAssertFalse(app.staticTexts["ai.key.notice"].exists)
        XCTAssertEqual(app.buttons["ai.test.vision"].label, "测试本机图片")
        capture(name: "13-apple-ai")
        tap(app.segmentedControls.buttons["云端 API"])
        let key = app.secureTextFields["ai.key"]
        tap(key)
        XCTAssertTrue(app.buttons["input.dismiss"].waitForExistence(timeout: 8))
        XCTAssertEqual(app.buttons["input.dismiss"].label, "收起键盘")
        key.typeText("simulator-sample")
        capture(name: "19-api-entry")
        tap(app.buttons["input.next"])
        XCTAssertTrue(app.staticTexts["文本模型"].waitForExistence(timeout: 5))
        tap(app.buttons["input.previous"])
        tap(app.buttons["input.dismiss"])
        let text = app.buttons["ai.test.text"]
        let photo = app.buttons["ai.test.vision"]
        reveal(photo, in: app)
        capture(name: "14-api")
        for button in [text, photo] {
            XCTAssertTrue(button.waitForExistence(timeout: 8))
            XCTAssertTrue(button.isHittable)
            XCTAssertTrue(button.isEnabled)
        }
        tap(app.navigationBars["AI 引擎设置"].buttons["取消"])
        XCTAssertTrue(app.navigationBars["自己"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testMindCheckInPersistsCanBeEditedAndDeletedWithoutHealthAccess() throws {
        let app = launch()
        reveal(app.buttons["wellbeing.mind"], in: app)
        tap(app.buttons["wellbeing.mind"])
        XCTAssertTrue(app.navigationBars["心理状态"].waitForExistence(timeout: 6))
        let save = app.buttons["mind.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        try XCTSkipIf(app.buttons["mind.delete"].exists, "请使用空白模拟器，以免修改已有自评")
        XCTAssertFalse(save.isEnabled)
        tap(app.buttons["mind.心情.4"])
        tap(app.buttons["mind.压力.2"])
        XCTAssertFalse(save.isEnabled)
        tap(app.buttons["mind.精力.5"])
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: save)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 5), .completed)
        capture(name: "09-mind")
        tap(save)
        XCTAssertTrue(app.buttons["mind.delete"].waitForExistence(timeout: 5))
        tap(app.buttons["mind.心情.5"])
        tap(save)
        let saved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == false"), object: save)
        XCTAssertEqual(XCTWaiter.wait(for: [saved], timeout: 5), .completed)
        app.terminate()
        app.launch()
        waitForHome(app)
        reveal(app.buttons["wellbeing.mind"], in: app)
        tap(app.buttons["wellbeing.mind"])
        let chosen = app.buttons["mind.心情.5"]
        XCTAssertTrue(chosen.waitForExistence(timeout: 5))
        XCTAssertTrue(chosen.isSelected)
        let month = app.segmentedControls.buttons["28 天"]
        let stress = app.segmentedControls.buttons["压力"]
        scrollContent(in: app, by: 0.40)
        tap(month)
        tap(stress)
        XCTAssertTrue(month.isSelected && stress.isSelected)
        capture(name: "10-trend")
        if !app.buttons["关闭"].exists || !app.buttons["mind.delete"].isHittable {
            scrollContent(in: app, by: -0.33)
        }
        tap(app.buttons["mind.delete"])
        tap(app.alerts.buttons["取消"])
        tap(app.buttons["mind.delete"])
        tap(app.alerts.buttons["删除"])
        let removed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: app.buttons["mind.delete"])
        XCTAssertEqual(XCTWaiter.wait(for: [removed], timeout: 5), .completed)
        XCTAssertFalse(save.isEnabled)
        tap(app.buttons["关闭"])
    }

    @MainActor
    func testFitnessAgeFromManualInputsWithoutHealthAccess() throws {
        let app = launch()
        reveal(app.buttons["wellbeing.fitness"], in: app)
        tap(app.buttons["wellbeing.fitness"])
        XCTAssertTrue(app.navigationBars["身体年龄"].waitForExistence(timeout: 6))
        try XCTSkipIf(app.buttons["fitness.edit"].exists, "请使用空白模拟器，以免修改已有评估")
        tap(app.buttons["fitness.profile"])
        XCTAssertTrue(app.navigationBars["身体档案与热量目标"].waitForExistence(timeout: 5))
        tap(app.navigationBars["身体档案与热量目标"].buttons["保存"])
        let waist = app.textFields["fitness.waist"]
        reveal(waist, in: app)
        tap(waist)
        waist.typeText("90")
        XCTAssertTrue(app.buttons["input.previous"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["input.previous"].label, "上一项")
        XCTAssertEqual(app.buttons["input.next"].label, "下一项")
        XCTAssertFalse(app.buttons["input.previous"].isEnabled)
        capture(name: "18-number-pad")
        let pulse = app.textFields["fitness.pulse"]
        tap(app.buttons["input.next"])
        pulse.typeText("70")
        tap(app.buttons["input.dismiss"])
        XCTAssertEqual(waist.value as? String, "90")
        XCTAssertEqual(pulse.value as? String, "70")
        let weekly = app.buttons["2–3 次"]
        reveal(weekly, in: app)
        tap(weekly)
        XCTAssertTrue(weekly.isSelected)
        let incomplete = app.buttons["fitness.completeExercise"]
        XCTAssertTrue(incomplete.waitForExistence(timeout: 6))
        XCTAssertTrue(incomplete.label.contains("每次时长和通常强度"))
        XCTAssertFalse(app.buttons["fitness.save"].isEnabled)
        tap(incomplete)
        let duration = app.buttons["至少 30 分钟"]
        reveal(duration, in: app)
        tap(duration)
        XCTAssertTrue(duration.isSelected)
        XCTAssertTrue(incomplete.label.contains("通常强度"))
        XCTAssertFalse(incomplete.label.contains("每次时长"))
        let effort = app.buttons["气喘出汗"]
        reveal(effort, in: app)
        tap(effort)
        XCTAssertTrue(effort.isSelected)
        XCTAssertFalse(incomplete.exists)
        let sleep = app.textFields["fitness.sleep"]
        reveal(sleep, in: app)
        tap(sleep)
        sleep.typeText("8")
        for (key, value) in [("regularity", "28"), ("steps", "9200"), ("lowZone", "120"),
                             ("highZone", "20"), ("strength", "75"), ("oxygen", "48"), ("fat", "18")] {
            tap(app.buttons["input.next"])
            let field = app.textFields["fitness.\(key)"]
            field.typeText(value)
            XCTAssertEqual(field.value as? String, value)
        }
        XCTAssertFalse(app.buttons["input.next"].isEnabled)
        tap(app.buttons["input.dismiss"])
        let save = app.buttons["fitness.save"]
        reveal(save, in: app)
        capture(name: "11-fitness-input")
        XCTAssertTrue(save.isEnabled, "十项数据和问卷均已完成，应可保存")
        tap(save)
        guard app.buttons["fitness.edit"].waitForExistence(timeout: 25) else {
            capture(name: "00-after-save")
            XCTFail("保存后没有打开结果页。弹窗 \(app.alerts.count)，仍在编辑 \(save.exists)")
            return
        }
        XCTAssertTrue(app.staticTexts["fitness.result"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["fitness.result"].isHittable)
        let firstLabel = app.staticTexts["fitness.result"].label
        XCTAssertTrue(firstLabel.contains("23.4"), "构造档案 25 岁，十项贡献合计 −1.6 岁")
        capture(name: "12-fitness-age")
        let factorsJump = app.buttons["fitness.jump.factors"]
        let trendJump = app.buttons["fitness.jump.trend"]
        reveal(factorsJump, in: app)
        tap(factorsJump)
        let factorsVisible = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND hittable == true"),
            object: app.staticTexts["fitness.factors.heading"]
        )
        XCTAssertEqual(XCTWaiter.wait(for: [factorsVisible], timeout: 8), .completed)
        capture(name: "15-factors")
        for _ in 0..<3 where !trendJump.isHittable { app.swipeDown() }
        tap(trendJump)
        let trendVisible = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND hittable == true"),
            object: app.staticTexts["fitness.trend.heading"]
        )
        XCTAssertEqual(XCTWaiter.wait(for: [trendVisible], timeout: 8), .completed)
        capture(name: "16-trend")
        app.terminate()
        app.launch()
        waitForHome(app)
        reveal(app.buttons["wellbeing.fitness"], in: app)
        tap(app.buttons["wellbeing.fitness"])
        XCTAssertTrue(app.staticTexts["fitness.result"].waitForExistence(timeout: 15))
        XCTAssertEqual(app.staticTexts["fitness.result"].label, firstLabel)
        tap(app.buttons["fitness.edit"])
        XCTAssertTrue(waist.waitForExistence(timeout: 6))
        XCTAssertEqual(waist.value as? String, "90.0")
        XCTAssertEqual(pulse.value as? String, "70.0")
        XCTAssertFalse(save.isEnabled)
        capture(name: "17-filled")
        tap(app.buttons["关闭"])
        XCTAssertTrue(app.buttons["wellbeing.fitness"].waitForExistence(timeout: 6))
    }
    #endif

    @MainActor
    private func scrollContent(in app: XCUIApplication, by fraction: CGFloat) {
        let y: CGFloat = fraction > 0 ? 0.77 : 0.26
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y - fraction))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
    }

    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<3 {
            if element.exists && element.isHittable && app.frame.contains(CGPoint(x: element.frame.midX, y: element.frame.midY)) { return }
            app.swipeUp()
        }
    }

    @MainActor
    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let ready: Bool
        if #available(iOS 18.0, *) {
            ready = element.wait(for: \.isHittable, toEqual: true, timeout: 25)
        } else {
            let check = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "exists == true AND hittable == true"), object: element
            )
            ready = XCTWaiter.wait(for: [check], timeout: 25) == .completed
        }
        guard ready else {
            capture(name: "00-tap")
            return XCTFail("控件未进入可点击状态", file: file, line: line)
        }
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
