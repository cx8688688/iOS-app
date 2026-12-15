import XCTest
@testable import ShiCheng

final class GuidebookTests: XCTestCase {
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
