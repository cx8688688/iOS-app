import XCTest
@testable import ShiCheng

final class GuidebookTests: XCTestCase {
    func testBeijingIsFeaturedAndEachCityHasItsOwnDirectory() throws {
        let guide = try Guidebook.bundled()
        XCTAssertEqual(guide.cityEntries.map(\.city), ["北京", "泉州"])
        XCTAssertEqual(Passport().selected(in: guide).id, "beijing.roofline")
        let routes = guide.routes(in: "beijing")
        XCTAssertEqual(routes.map(\.theme), [.heritage, .photo, .taste])
        XCTAssertEqual(routes.map(\.duration), [60, 75, 80])
        XCTAssertEqual(routes.flatMap(\.spots).count, 11)
        XCTAssertEqual(routes.flatMap(\.stops).compactMap(\.frames).count, 3)
        XCTAssertEqual(routes.flatMap(\.stops).compactMap(\.question).count, 5)
        XCTAssertEqual(Set(guide.trails.map(\.badge)).count, 6)
        XCTAssertTrue(routes.allSatisfy { $0.highlights.count == 2 && $0.brief != nil })
        XCTAssertEqual(guide.directory(in: "beijing", query: "LǗDAGUN", category: .food).first?.places.first?.id, "ludagun")
        XCTAssertEqual(guide.directory(in: "beijing", query: "银锭桥", category: .landmark).first?.id, "beijing.lakeside")
        XCTAssertTrue(guide.directory(in: "beijing", query: "金鱼巷", category: nil).isEmpty)
        XCTAssertTrue(guide.directory(in: "quanzhou", query: "故宫", category: nil).isEmpty)
    }

    func testBeijingMapSearchUsesEachStopsDistrictAndPublicMeetingPoint() throws {
        let guide = try Guidebook.bundled()
        let route = guide.featured
        XCTAssertEqual(route.stops.map { $0.mapQuery(in: route) },
                       ["北京市东城区 故宫东北角楼", "北京市东城区 故宫博物院神武门", "北京市西城区 景山公园南门"])
        let lake = try XCTUnwrap(guide.trail("beijing.lakeside"))
        XCTAssertEqual(lake.stops[1].mapQuery(in: lake), "北京市西城区 烟袋斜街")
        XCTAssertFalse(lake.first.acceptsMapResult("鼓楼", latitude: 24.91, longitude: 118.59, in: lake))
        XCTAssertFalse(lake.first.acceptsMapResult("鼓楼大街站", latitude: lake.latitude, longitude: lake.longitude, in: lake))
        let food = try XCTUnwrap(guide.trail("beijing.qianmen"))
        let sweet = try XCTUnwrap(food.search("驴打滚", category: .food).first)
        XCTAssertEqual(food.stop(for: sweet)?.mapQuery(in: food), "北京市东城区 鲜鱼口")
        XCTAssertEqual(food.stops.last?.mapQuery(in: food), "北京市西城区 大栅栏商业街")
    }

    func testDuplicateFrameIDsAndMissingFeaturedRouteAreRejected() throws {
        XCTAssertThrowsError(try transformedGuide { $0.removeAll { ($0["id"] as? String) == "beijing.roofline" } })
        XCTAssertThrowsError(try transformedGuide { routes in
            let index = try XCTUnwrap(routes.firstIndex { ($0["id"] as? String) == "beijing.lakeside" })
            var stops = try XCTUnwrap(routes[index]["stops"] as? [[String: Any]])
            let frame = ["id": "same", "label": "重复"]
            stops[0]["frames"] = [frame, frame]
            routes[index]["stops"] = stops
        })
    }

    func testQuanzhouContentAndPhotography() throws {
        let guide = try Guidebook.bundled()
        let t = guide.first
        XCTAssertEqual(t.stops.map(\.id), ["clock", "west", "temple"])
        XCTAssertEqual(t.duration, 90)
        XCTAssertEqual(t.highlights.map(\.id), ["west", "runbing"])
        XCTAssertEqual(t.fan, ["runbing", "clock", "alley", "cake", "quanzhou"])
        XCTAssertEqual(t.spots.count, 5)
        XCTAssertEqual(t.first.question?.answerLabel, "秒针")
        XCTAssertEqual(t.stop("temple")?.question?.answerLabel, "东塔")
        XCTAssertTrue(t.spots.allSatisfy { $0.source.scheme == "https" })
    }

    func testSearchUnderstandsPinyinCategoryAndMultipleTerms() throws {
        let t = try Guidebook.bundled().first
        XCTAssertEqual(t.search("   ", category: nil).count, 5)
        XCTAssertEqual(t.search("ZhongLou", category: nil).map(\.id), ["clock"])
        XCTAssertEqual(t.search("  西街   甜品 ", category: .food).map(\.id), ["cake"])
        XCTAssertEqual(t.search("润饼", category: .food).map(\.id), ["runbing"])
        XCTAssertEqual(t.search("双塔", category: .landmark).map(\.id), ["temple"])
        XCTAssertTrue(t.search("不存在的地点", category: nil).isEmpty)
        XCTAssertTrue(t.search("西街润饼", category: .landmark).isEmpty)
    }

    func testFoodDetailsLinkToTheStreetRatherThanInventingRestaurant() throws {
        let t = try Guidebook.bundled().first
        for food in t.search("", category: .food) {
            XCTAssertEqual(t.stop(for: food)?.id, "west")
        }
    }

    func testOnlyPublicPlaceNamesNearTheCityAreAccepted() throws {
        let t = try Guidebook.bundled().first
        let c = t.first
        XCTAssertTrue(c.acceptsMapResult("钟楼（泉州）", latitude: t.latitude, longitude: t.longitude, in: t))
        XCTAssertFalse(c.acceptsMapResult("泉州钟楼停车场", latitude: t.latitude, longitude: t.longitude, in: t))
        XCTAssertFalse(c.acceptsMapResult("钟楼", latitude: 34.26, longitude: 108.94, in: t))
        XCTAssertFalse(c.acceptsMapResult("钟楼", latitude: .nan, longitude: t.longitude, in: t))
        XCTAssertFalse(c.acceptsMapResult(nil, latitude: t.latitude, longitude: t.longitude, in: t))
    }

    func testRejectsMalformedOrEmptyCatalog() throws {
        for payload in ["{}", "false", "{\"version\":1,\"trails\":[]}", "{\"version\":2,\"trails\":[]}"] {
            XCTAssertThrowsError(try Guidebook.decode(Data(payload.utf8)))
        }
    }

    func testAddingIndependentCitiesPreservesSameNamedStopProgress() throws {
        let guide = try transformedGuide { routes in
            var another = routes[0]
            another["id"] = "test.tour"
            another["cityID"] = "test"
            another["city"] = "测试城市"
            routes.append(another)
        }
        var passport = Passport()
        let first = guide.first
        let second = try XCTUnwrap(guide.trail("test.tour"))
        passport[first].checkIn("west", in: first, at: .distantPast)
        passport[first].toggleSaved("cake", in: first)
        passport.select("test.tour", in: guide)
        XCTAssertEqual(passport.selected(in: guide).city, "测试城市")
        XCTAssertEqual(passport[second], Journey())
        passport[second].toggleSaved("clock", in: second)
        passport.select("unknown", in: guide)
        XCTAssertEqual(passport.selected(in: guide).id, second.id)
        passport.select(first.id, in: guide)
        XCTAssertEqual(passport[first].visits.count, 1)
        XCTAssertEqual(passport[first].saved, ["cake"])
        XCTAssertEqual(passport[second].saved, ["clock"])
    }

    func testRejectsDuplicateRoutesAndInvalidCoordinates() throws {
        XCTAssertThrowsError(try transformedGuide { $0.append($0[0]) })
        XCTAssertThrowsError(try transformedGuide { $0[0]["center"] = [] })
        XCTAssertThrowsError(try transformedGuide { $0[0]["center"] = [35, 200] })
        XCTAssertThrowsError(try transformedGuide { $0[0]["stops"] = [] })
        XCTAssertThrowsError(try transformedGuide { $0[0]["source"] = "file:///tmp/invalid" })
    }

    func testRejectsDuplicateStopsAndIncorrectAnswerKeys() throws {
        XCTAssertThrowsError(try transformedGuide { routes in
            var stops = try XCTUnwrap(routes[0]["stops"] as? [[String: Any]])
            stops.append(stops[0])
            routes[0]["stops"] = stops
        })
        XCTAssertThrowsError(try transformedGuide { routes in
            var stops = try XCTUnwrap(routes[0]["stops"] as? [[String: Any]])
            var question = try XCTUnwrap(stops[0]["question"] as? [String: Any])
            question["answer"] = "invalid"
            stops[0]["question"] = question
            routes[0]["stops"] = stops
        })
    }

    private func transformedGuide(_ edit: (inout [[String: Any]]) throws -> Void) throws -> Guidebook {
        #if SWIFT_PACKAGE
        let path = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Core/Guidebook.json")
        #else
        let bundle = Bundle.main
        let path = try XCTUnwrap(bundle.url(forResource: "Guidebook", withExtension: "json"))
        #endif
        let data = try Data(contentsOf: path)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var trails = try XCTUnwrap(object["trails"] as? [[String: Any]])
        try edit(&trails)
        object["trails"] = trails
        return try Guidebook.decode(JSONSerialization.data(withJSONObject: object))
    }
}
