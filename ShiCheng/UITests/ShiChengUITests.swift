import XCTest

final class ShiChengUITests: XCTestCase {
    private var app: XCUIApplication!
    private var run: String!

    override func setUpWithError() throws {
        continueAfterFailure = false
        run = UUID().uuidString
        app = XCUIApplication()
        app.launchEnvironment["SHICHENG_TEST_RUN"] = run
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    }

    override func tearDownWithError() throws {
        if let testRun, testRun.totalFailureCount > 0, app.state == .runningForeground {
            capture("失败现场-" + name)
        }
        app.terminate()
    }

    func testFirstWalkWithoutLocationOrCluesAndReload() {
        launchQuanzhou()
        capture("发现")
        tap("walk.start")
        station("泉州钟楼")
        capture("钟楼漫游")
        tap("walk.checkIn")
        station("西街")
        tap("taste.cake")
        XCTAssertTrue(element("taste.cake").isSelected)
        capture("西街小吃")
        tap("walk.checkIn")
        station("开元寺双塔")
        tap("walk.checkIn")
        XCTAssertTrue(element("passport.badge").waitForExistence(timeout: 5))
        XCTAssertTrue(element("passport.badge").label.contains("已点亮"))
        capture("城市护照")
        tap("passport.postcard")
        XCTAssertTrue(element("postcard.image").waitForExistence(timeout: 6))
        XCTAssertTrue(element("postcard.share").exists)
        capture("纪念票预览")
        app.terminate()
        launch()
        tap("tab.passport")
        XCTAssertTrue(element("passport.badge").waitForExistence(timeout: 5))
        XCTAssertTrue(element("passport.badge").label.contains("已点亮"))
    }

    func testOptionalObservationRetryAndReveal() {
        launchQuanzhou()
        tap("walk.start")
        tap("walk.clues")
        tap("clue.hour")
        XCTAssertTrue(element("clue.retry").waitForExistence(timeout: 4))
        tap("clue.second")
        XCTAssertTrue(element("clue.answer").waitForExistence(timeout: 4))
        capture("钟楼观察")
        tap("walk.checkIn")
        station("西街")
        tap("taste.runbing")
        tap("taste.cake")
        tap("walk.checkIn")
        station("开元寺双塔")
        tap("clue.skip")
        tap("walk.checkIn")
        XCTAssertTrue(element("passport.badge").waitForExistence(timeout: 4))
        tap("passport.journal")
        XCTAssertTrue(app.staticTexts["想尝一口满煎糕"].waitForExistence(timeout: 4))
    }

    func testSaveSearchVisitAndRemove() {
        launchQuanzhou()
        tap("tab.saved")
        tap("saved.explore")
        tap("save.runbing")
        tap("panel.done")
        XCTAssertTrue(element("saved.runbing").waitForExistence(timeout: 4))
        app.terminate()
        launch()
        tap("tab.saved")
        tap("saved.runbing")
        tap("detail.walk")
        station("西街")
        tap("tab.saved")
        tap("save.runbing")
        XCTAssertTrue(element("saved.explore").waitForExistence(timeout: 4))
    }

    func testSearchHasRecoveryAndPinyin() {
        launchQuanzhou()
        tap("search")
        let field = app.textFields["search.query"]
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        field.tap()
        field.typeText("zzzzz\n")
        tap("search.reset")
        field.tap()
        field.typeText("zhonglou\n")
        XCTAssertTrue(element("result.clock").waitForExistence(timeout: 4))
        XCTAssertFalse(element("result.west").exists)
    }

    func testDiscoverCardsAndInviteAboveTabBarAndBuildLabel() {
        launchQuanzhou()
        tap("save.west")
        XCTAssertTrue(element("save.west").label.contains("取消收藏"))
        tap("place.west")
        XCTAssertTrue(element("detail.map").waitForExistence(timeout: 6))
        tap("panel.done")
        tap("discover.invite")
        XCTAssertTrue(element("invite.image").waitForExistence(timeout: 8))
        tap("panel.done")
        tap("tab.saved")
        XCTAssertTrue(element("saved.west").waitForExistence(timeout: 5))
        tap("tab.passport")
        tap("passport.about")
        let version = element("about.version")
        XCTAssertTrue(version.waitForExistence(timeout: 5))
        XCTAssertNotNil(version.label.range(of: #"版本 \d+\.\d+(\.\d+)? · 构建 \d+"#, options: .regularExpression))
    }

    func testDirectSelectionChangingPaceAndDeferring() {
        launchQuanzhou()
        tap("walk.start")
        tap("walk.stops")
        tap("pace.quick")
        capture("路线安排")
        tap("stop.temple")
        station("开元寺双塔")
        visibleGuideAction("walk.defer").tap()
        station("泉州钟楼")
        tap("walk.stops")
        XCTAssertTrue(element("plan.progress").waitForExistence(timeout: 4))
        XCTAssertTrue(element("plan.progress").label.contains("0"))
        XCTAssertTrue(element("pace.quick").isSelected)
    }

    func testNotePersistsAndUndoRequiresConfirmation() {
        launchQuanzhou()
        tap("walk.start")
        tap("walk.checkIn")
        station("西街")
        tap("tab.passport")
        tap("passport.journal")
        tap("journal.edit.clock")
        let text = app.textViews["note.body"]
        XCTAssertTrue(text.waitForExistence(timeout: 4))
        text.tap()
        text.typeText("Morning walk")
        tap("note.save")
        XCTAssertTrue(element("journal.note.clock").waitForExistence(timeout: 4))
        capture("漫游手记")
        app.terminate()
        launch()
        tap("tab.passport")
        tap("passport.journal")
        XCTAssertTrue(app.staticTexts["Morning walk"].waitForExistence(timeout: 4))
        tap("journal.undo.clock")
        let confirm = app.buttons["撤销钟楼打卡"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 4))
        confirm.tap()
        XCTAssertTrue(app.staticTexts["手记还是空的"].waitForExistence(timeout: 4))
    }

    func testMapAllowsManualSelectionWithoutLocationRequest() {
        launchQuanzhou()
        tap("walk.start")
        visibleGuideAction("walk.map").tap()
        XCTAssertTrue(element("map.location").waitForExistence(timeout: 5))
        tap("map.west")
        tap("map.walk")
        station("西街")
    }

    func testLargerTypeKeepsNavigationReachable() {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        launchQuanzhou()
        XCTAssertGreaterThanOrEqual(element("discover.schedule").frame.minY,
                                    element("discover.plan").frame.maxY - 1)
        capture("大字体发现")
        tap("walk.start")
        station("泉州钟楼")
        capture("大字体漫游")
        tap("walk.checkIn")
        station("西街")
        tap("tab.saved")
        XCTAssertTrue(element("saved.explore").waitForExistence(timeout: 5))
        capture("大字体收藏空状态")
    }

    func testTwoStopOutingDoesNotUnlockTheBadge() {
        launchQuanzhou()
        tap("discover.schedule")
        tap("time.60")
        tap("time.buffer")
        tap("time.apply")
        station("泉州钟楼")
        tap("walk.checkIn")
        station("西街")
        XCTAssertTrue(element("walk.reschedule").waitForExistence(timeout: 4))
        tap("taste.cake")
        tap("walk.checkIn")
        let alert = app.alerts["这段行程走完了"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["先收进护照"].tap()
        XCTAssertTrue(element("passport.badge").waitForExistence(timeout: 5))
        XCTAssertTrue(element("passport.badge").label.contains("还差 1 站"))
        XCTAssertFalse(element("passport.postcard").exists)
        tap("tab.walk")
        station("开元寺双塔")
    }

    func testRouteAlbumKeepsTheOldJourney() {
        launchQuanzhou()
        tap("walk.start")
        tap("walk.checkIn")
        station("西街")
        tap("tab.discover")
        tap("theme.photo")
        capture("摄影发现")
        tap("walk.start")
        station("中山路骑楼")
        tap("walk.checkIn")
        station("金鱼巷")
        app.terminate()
        launch()
        tap("tab.passport")
        tap("passport.album")
        XCTAssertTrue(element("album.taste").waitForExistence(timeout: 4))
        capture("泉州徽章册")
        tap("album.classic")
        tap("tab.walk")
        station("西街")
        tap("tab.discover")
        tap("theme.photo")
        tap("walk.start")
        station("金鱼巷")
    }

    func testInviteBeforeWalkingAndShareOnlyWhenReady() {
        launchQuanzhou()
        tap("theme.taste")
        capture("寻味发现")
        tap("discover.plan")
        tap("plan.invite")
        XCTAssertTrue(element("invite.image").waitForExistence(timeout: 6))
        XCTAssertTrue(element("invite.share").exists)
        capture("寻味路线邀请卡")
        tap("panel.done")
        tap("tab.passport")
        XCTAssertFalse(element("passport.postcard").exists)
        tap("tab.walk")
        station("东街烧肉粽")
    }

    func testCrossRouteSearchAndSavedDetail() {
        launchQuanzhou()
        tap("search")
        let field = app.textFields["search.query"]
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        field.tap()
        field.typeText("jinyuxiang\n")
        XCTAssertTrue(element("result.fishlane").waitForExistence(timeout: 4))
        XCTAssertTrue(element("result.riceballs").waitForExistence(timeout: 4))
        tap("save.riceballs")
        tap("panel.done")
        tap("tab.walk")
        station("泉州钟楼")
        tap("tab.saved")
        capture("跨路线收藏")
        tap("saved.riceballs")
        tap("detail.walk")
        station("金鱼巷元宵圆")
    }

    func testTimePlanWithNoRoomCannotStart() {
        launchQuanzhou()
        tap("discover.schedule")
        tap("time.route.taste", byPage: true)
        XCTAssertTrue(element("time.route.taste").isSelected)
        tap("time.30", byPage: true)
        tap("time.buffer")
        XCTAssertTrue(element("time.route.taste").isSelected)
        XCTAssertTrue(element("time.30").isSelected)
        XCTAssertFalse(element("time.apply").isEnabled)
        tap("time.90")
        XCTAssertTrue(element("time.apply").isEnabled)
        capture("按时间选路线")
        tap("time.apply")
        station("东街烧肉粽")
    }

    func testPreferLastStationAndRecalculateAfterVisit() {
        launchQuanzhou()
        tap("discover.schedule")
        tap("time.60")
        tap("time.buffer")
        tap("time.plus")
        let finish = app.segmentedControls["time.priority"].buttons["保留终点"]
        XCTAssertTrue(finish.waitForExistence(timeout: 4))
        finish.tap()
        XCTAssertTrue(element("time.apply").label.contains("50 分钟"))
        tap("time.apply")
        station("西街")
        tap("walk.checkIn")
        station("开元寺双塔")
        let reschedule = visibleGuideAction("walk.reschedule")
        capture("途中重排")
        reschedule.tap()
        XCTAssertTrue(element("time.budget").waitForExistence(timeout: 4))
        XCTAssertTrue(element("time.budget").label.contains("40"))
        XCTAssertTrue(finish.isSelected)
    }

    func testBeijingHeritageAndReturnFromQuanzhou() {
        launch()
        XCTAssertTrue(element("walk.start").label.contains("从角楼到景山"))
        capture("北京寻古")
        tap("walk.start")
        station("故宫东北角楼")
        tap("walk.clues")
        tap("clue.finial")
        XCTAssertTrue(element("clue.answer").waitForExistence(timeout: 6))
        capture("角楼寻古")
        tap("walk.checkIn")
        station("神武门外")
        tap("tab.discover")
        tap("city")
        XCTAssertTrue(element("city.beijing.roofline").waitForExistence(timeout: 5))
        capture("城市与路线")
        tap("city.quanzhou.old-town", byPage: true)
        tap("walk.start")
        station("泉州钟楼")
        tap("tab.discover")
        tap("city")
        tap("city.beijing.roofline")
        tap("walk.start")
        station("神武门外")
        tap("walk.checkIn")
        station("景山公园南门")
        tap("walk.checkIn")
        XCTAssertTrue(element("passport.badge").waitForExistence(timeout: 5))
        XCTAssertTrue(element("passport.badge").label.contains("金顶入画"))
        capture("北京城市护照")
    }

    func testBeijingFramesSurviveRelaunchAndMakeTicket() {
        launch()
        tap("theme.photo")
        capture("北京摄影")
        tap("walk.start")
        station("北京鼓楼")
        tap("frame.red")
        XCTAssertTrue(element("frame.red").isSelected)
        tap("frame.shadow")
        XCTAssertFalse(element("frame.red").isSelected)
        capture("鼓楼选镜头")
        app.terminate()
        launch()
        tap("walk.start")
        station("北京鼓楼")
        XCTAssertTrue(element("frame.shadow").waitForExistence(timeout: 5))
        XCTAssertTrue(element("frame.shadow").isSelected)
        tap("walk.checkIn")
        station("烟袋斜街")
        tap("frame.window")
        tap("walk.checkIn")
        station("什刹海银锭桥")
        tap("frame.lake")
        tap("walk.checkIn")
        tap("passport.postcard")
        XCTAssertTrue(element("postcard.image").waitForExistence(timeout: 8))
        capture("什刹海纪念票")
    }

    func testBeijingSweetOrSavoryAndCrossDistrictSearch() {
        launch()
        tap("theme.taste")
        capture("北京寻味")
        tap("walk.start")
        station("前门大街")
        tap("walk.checkIn")
        station("鲜鱼口")
        tap("taste.chaogan")
        tap("taste.ludagun")
        XCTAssertTrue(element("taste.ludagun").isSelected)
        capture("鲜鱼口小吃")
        tap("walk.checkIn")
        station("大栅栏商业街")
        tap("tab.discover")
        tap("search")
        let field = app.textFields["search.query"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("yindingqiao\n")
        XCTAssertTrue(element("result.yinding").waitForExistence(timeout: 6))
        tap("result.yinding")
        tap("detail.walk")
        station("什刹海银锭桥")
    }

    func testCityGuideAndPlanPersistAcrossRelaunch() {
        app.launch()
        XCTAssertTrue(element("guide.list").waitForExistence(timeout: 10))
        capture("北京指南")
        tap("guide.list")
        XCTAssertTrue(element("guide.place.s2").waitForExistence(timeout: 8))
        capture("景点大全")
        tap("guide.place.s2")
        XCTAssertTrue(element("destination.s2").waitForExistence(timeout: 6))
        capture("故宫攻略")
        XCTAssertTrue(element("destination.gate").waitForExistence(timeout: 6))
        XCTAssertTrue(element("destination.address").exists)
        tap("destination.save.s2")
        tap("destination.visit")
        tap("destination.add")
        tap("add.day.2")
        XCTAssertTrue(element("destination.trip").waitForExistence(timeout: 6))
        tap("panel.done")
        app.terminate()
        app.launch()
        tap("guide.trip")
        XCTAssertTrue(element("trip.day.2").waitForExistence(timeout: 8))
        XCTAssertTrue(element("trip.day.2").isSelected)
        tap("trip.review.s2")
        XCTAssertTrue(element("trip.review.s2").isSelected)
        tap("panel.done")
        tap("tab.saved")
        tap("root.place.s2")
        XCTAssertTrue(element("destination.visit").waitForExistence(timeout: 5))
        XCTAssertTrue(element("destination.visit").isSelected)
        XCTAssertTrue(element("destination.save.s2").isSelected)
    }

    func testCityGuideSearchAndFilters() {
        app.launch()
        tap("guide.search")
        tap("guide.filter.免费")
        XCTAssertTrue(element("guide.place.m2").waitForExistence(timeout: 5))
        XCTAssertFalse(element("guide.place.s2").exists)
        tap("guide.reset")
        let field = app.textFields["city.query"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("gugong\n")
        XCTAssertTrue(element("guide.place.s2").waitForExistence(timeout: 6))
        XCTAssertFalse(element("guide.place.m2").exists)
        tap("guide.place.s2")
        XCTAssertTrue(element("destination.window").waitForExistence(timeout: 6))
        XCTAssertTrue(element("destination.window").label.contains("20:00"))
        tap("destination.calculate")
        XCTAssertTrue(element("destination.release").waitForExistence(timeout: 5))
        XCTAssertTrue(element("destination.release").label.contains("20:00"))
    }

    func testWinterClosureIsVisibleBeforeBuyingAndPlanning() {
        app.launch()
        tap("guide.search")
        let field = app.textFields["city.query"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("jinhaihu\n")
        tap("guide.place.s65")
        XCTAssertTrue(element("destination.notice").waitForExistence(timeout: 6))
        XCTAssertTrue(element("destination.noticeSource").exists)
        XCTAssertTrue(element("destination.add").isHittable)
        capture("开放公告")
    }

    func testCityDistrictsAndOnSiteDiscovery() {
        app.launch()
        tap("guide.areas")
        XCTAssertTrue(element("areas.东城区").waitForExistence(timeout: 6))
        capture("北京分区")
        tap("areas.东城区")
        XCTAssertTrue(element("area.advice").waitForExistence(timeout: 6))
        XCTAssertTrue(element("guide.count").label.contains("63"))
        capture("东城指南")
        tap("panel.done")
        tap("guide.discoveries")
        XCTAssertTrue(element("guide.count").waitForExistence(timeout: 6))
        XCTAssertTrue(element("guide.count").label.contains("37"))
        tap("guide.place.s2")
        XCTAssertTrue(element("destination.question").waitForExistence(timeout: 6))
        XCTAssertFalse(element("destination.answer").exists)
        tap("destination.reveal")
        let answer = element("destination.answer")
        XCTAssertTrue(answer.waitForExistence(timeout: 5))
        XCTAssertTrue(answer.label.contains("千龙吐水"))
        if !answer.isHittable { app.swipeUp() }
        capture("现场找一找")
        tap("destination.reveal")
        XCTAssertFalse(answer.exists)
    }

    func testFirstTimeVisitorCanChooseAndResetInterests() {
        app.launch()
        tap("guide.first")
        tap("selection.choice.看古都")
        XCTAssertTrue(element("selection.tip").label.contains("中轴"))
        XCTAssertTrue(element("guide.place.s2").exists)
        XCTAssertFalse(element("guide.place.s10").exists)
        capture("初到北京")
        tap("selection.all")
        XCTAssertTrue(element("guide.place.s10").waitForExistence(timeout: 5))
    }

    func testReplaceWithoutLosingTheOtherStations() {
        app.launch()
        tap("guide.ideas")
        tap("collection.故宫看尽屋脊")
        tap("ideas.add")
        tap("add.day.1")
        tap("ideas.trip")
        tap("trip.swap.s2")
        XCTAssertTrue(element("replacement.choose.s19").waitForExistence(timeout: 6))
        XCTAssertFalse(element("replacement.choose.s21").exists)
        capture("换个去处")
        tap("replacement.choose.s19")
        let confirm = app.alerts.buttons["确认替换"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 6))
        confirm.tap()
        XCTAssertTrue(element("trip.place.s19").waitForExistence(timeout: 6))
        XCTAssertTrue(element("trip.place.s21").exists)
        XCTAssertFalse(element("trip.place.s2").exists)
        app.terminate()
        app.launch()
        tap("guide.trip")
        XCTAssertTrue(element("trip.place.s19").waitForExistence(timeout: 6))
        XCTAssertTrue(element("trip.place.b4").exists)
    }

    func testSameDayBookingAndWalkInMuseums() {
        app.launch()
        tap("guide.tickets")
        tap("tickets.offset.0")
        XCTAssertTrue(element("tickets.offset.0").isSelected)
        tap("ticket.s2")
        XCTAssertTrue(element("destination.release").waitForExistence(timeout: 6))
        XCTAssertTrue(element("destination.release").label.contains("不售当日票"))
        tap("panel.done")
        tap("guide.tickets")
        tap("tickets.walkIn")
        tap("selection.choice.看常设展")
        XCTAssertTrue(element("selection.tip").label.contains("闭馆日"))
        XCTAssertTrue(element("guide.place.s17").waitForExistence(timeout: 6))
        XCTAssertTrue(element("guide.place.m18").exists)
        XCTAssertFalse(element("guide.place.b8").exists)
        capture("今天没预约")
    }

    func testCityBookingCalendarAndReadyMadeDay() {
        app.launch()
        tap("guide.tickets")
        XCTAssertTrue(element("tickets.search").waitForExistence(timeout: 6))
        capture("门票预约")
        tap("ticket.s2")
        XCTAssertTrue(element("destination.release").waitForExistence(timeout: 6))
        XCTAssertTrue(element("destination.release").label.contains("20:00"))
        tap("panel.done")
        tap("guide.ideas")
        XCTAssertTrue(element("collection.故宫看尽屋脊").waitForExistence(timeout: 6))
        capture("一日玩法")
        tap("collection.故宫看尽屋脊")
        XCTAssertTrue(element("ideas.add").waitForExistence(timeout: 8))
        tap("ideas.add")
        tap("add.day.1")
        tap("ideas.trip")
        XCTAssertTrue(element("trip.place.s2").waitForExistence(timeout: 6))
        capture("北京行程")
        tap("trip.date")
        tap("trip.confirmDate")
        XCTAssertTrue(element("trip.notice.s2").waitForExistence(timeout: 8))
        tap("trip.bookings")
        XCTAssertTrue(element("trip.booking.s2").waitForExistence(timeout: 6))
        capture("全程订票提醒")
        tap("trip.bookings")
        tap("trip.review.s2")
        XCTAssertTrue(element("trip.review.s2").isSelected)
        XCTAssertTrue(element("transfer.s21").waitForExistence(timeout: 6))
        XCTAssertTrue(element("transfer.tip.s21").label.contains("神武门"))
        tap("trip.place.s21")
        XCTAssertTrue(element("destination.s21").waitForExistence(timeout: 8))
    }

    private func launchQuanzhou() {
        app.launch()
        XCTAssertTrue(element("city").waitForExistence(timeout: 8))
        tap("city")
        tap("city.quanzhou.old-town", byPage: true)
        let expected = NSPredicate(format: "identifier == %@ AND label CONTAINS %@", "walk.start", "古城慢半拍")
        XCTAssertTrue(app.descendants(matching: .any).matching(expected).firstMatch.waitForExistence(timeout: 6))
    }

    private func launch() {
        app.launch()
        tap("tab.discover")
        XCTAssertTrue(element("walk.start").waitForExistence(timeout: 8))
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tap(_ id: String, byPage: Bool = false, file: StaticString = #filePath, line: UInt = #line) {
        let item = element(id)
        for _ in 0..<7 {
            let exists = item.exists || item.waitForExistence(timeout: 1)
            if exists, item.isHittable {
                item.tap()
                return
            }
            guard exists else {
                app.swipeUp()
                continue
            }
            let above = item.frame.midY < app.frame.midY
            if byPage {
                if above { app.swipeDown() } else { app.swipeUp() }
                continue
            }
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.975, dy: above ? 0.37 : 0.73))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.975, dy: above ? 0.73 : 0.37))
            start.press(forDuration: 0.12, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.18)
        }
        XCTFail("无法点按 \(id)", file: file, line: line)
    }

    private func visibleGuideAction(_ id: String, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let item = element(id)
        let scroll = app.scrollViews.firstMatch
        let footer = element("walk.checkIn")
        XCTAssertTrue(footer.waitForExistence(timeout: 6), file: file, line: line)
        let viewport = scroll.frame
        let bottom = min(viewport.maxY, footer.frame.minY)
        for _ in 0..<3 {
            if item.exists, item.frame.maxY <= bottom, item.isHittable { break }
            scroll.swipeUp()
        }
        XCTAssertTrue(item.waitForExistence(timeout: 6), file: file, line: line)
        XCTAssertTrue(item.isHittable, "\(id) 无法操作", file: file, line: line)
        XCTAssertGreaterThanOrEqual(item.frame.minY, viewport.minY, file: file, line: line)
        XCTAssertLessThanOrEqual(item.frame.maxY, bottom, "\(id) 被固定操作栏遮挡", file: file, line: line)
        return item
    }

    private func station(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let shown = NSPredicate(format: "identifier == %@ AND label == %@", "walk.current", name)
        let title = app.descendants(matching: .any).matching(shown).firstMatch
        XCTAssertTrue(title.exists || title.waitForExistence(timeout: 25), "当前站未切换到\(name)", file: file, line: line)
    }

    private func capture(_ title: String) {
        let shot = XCTAttachment(data: XCUIScreen.main.screenshot().pngRepresentation, uniformTypeIdentifier: "public.png")
        shot.name = title
        shot.lifetime = .keepAlways
        add(shot)
    }
}
