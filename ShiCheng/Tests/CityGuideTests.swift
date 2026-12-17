import XCTest
@testable import ShiCheng

final class CityGuideTests: XCTestCase {
    private func guide() throws -> CityGuide {
        try CityGuide.bundled(trails: Guidebook.bundled())
    }

    func testCatalogKeepsBothOfficialDirectoriesAndLocalFinds() throws {
        let city = try guide()
        XCTAssertEqual(city.places.count, 480)
        XCTAssertEqual(Set(city.places.map(\.name)).count, 480)
        XCTAssertEqual(city.places.filter { $0.id.hasPrefix("s") }.count, 205)
        XCTAssertEqual(city.places.filter { $0.has("博物馆") }.count >= 203, true)
        XCTAssertEqual(city.places.filter { $0.id.hasPrefix("m") }.count, 176)
        XCTAssertEqual(city.places.filter { $0.id.hasPrefix("b") }.count, 99)
        XCTAssertEqual(city.places.compactMap(\.ticket).count, 153)
        XCTAssertEqual(Set(city.places.map(\.district)), Set(CityGuide.districts))
        XCTAssertEqual(Set(city.places.map(\.kind)), Set(CityGuide.kinds))
        XCTAssertEqual(city.places.compactMap(\.walk).count, 9)
        XCTAssertEqual(city.themes.count, 13)
        XCTAssertEqual(city.plans.count, 15)
        XCTAssertEqual(city.tips.count, 9)
    }

    func testNamesDistrictsPinyinAndAccurateFreeFilter() throws {
        let city = try guide()
        XCTAssertEqual(city.search("  GŪGÔNG  ").first?.id, "s2")
        XCTAssertEqual(city.search("古代中国 东城").first?.id, "m2")
        XCTAssertEqual(city.search("大裤衩").first?.id, "b24")
        XCTAssertEqual(city.search("八达岭", district: "怀柔区").count, 0)
        XCTAssertEqual(city.search("百花山", district: "房山区").first?.id, "s134")
        XCTAssertEqual(city.search("百花山", district: "门头沟区").first?.id, "s118")
        XCTAssertNotEqual(city.place("s134")?.source, city.place("s118")?.source)
        XCTAssertNotEqual(city.place("s116")?.source, city.place("s128")?.source)
        let free = city.search(kind: "博物馆", filters: ["免费", "需预约", "室内"])
        XCTAssertTrue(free.contains { $0.id == "m2" })
        XCTAssertTrue(free.allSatisfy { $0.ticket?.free == true && $0.ticket?.reserved == true && $0.tags.contains("室内") })
        XCTAssertFalse(city.search(filters: ["免费"]).contains { $0.id == "b35" })
        XCTAssertTrue(city.search("挂在月亮上的大象").isEmpty)
    }

    func testAdviceAndDayIdeasResolveWithoutMissingOrDuplicateStops() throws {
        let city = try guide()
        for idea in city.plans {
            let stops = city.items(idea.ids)
            XCTAssertEqual(stops.compactMap(\.ticket).count, idea.ids.count)
            var trip = CityTrip()
            XCTAssertEqual(trip.append(idea.ids, to: 1), idea.ids.count)
            XCTAssertEqual(trip.append(idea.ids, to: 1), 0)
            XCTAssertEqual(trip.append(idea.ids, to: 7), 0)
            XCTAssertEqual(trip.currentIDs, idea.ids)
        }
        for place in city.places {
            guard let advice = place.ticket else { continue }
            XCTAssertNotNil(city.place(advice.alternative)?.ticket)
            XCTAssertFalse(advice.nearby.isEmpty)
            XCTAssertTrue(city.items(advice.nearby).count == advice.nearby.count)
            XCTAssertFalse(advice.alternative == place.id)
        }
    }

    func testMapsUseBeijingAndDistrictWithoutCoordinatesOrUserData() throws {
        for place in try guide().places {
            let link = try XCTUnwrap(place.mapURL)
            XCTAssertEqual(link.scheme, "https")
            XCTAssertEqual(link.host, "maps.apple.com")
            let query = try XCTUnwrap(URLComponents(url: link, resolvingAgainstBaseURL: false)?.queryItems)
            XCTAssertEqual(query, [URLQueryItem(name: "q", value: "北京市\(place.district) \(place.name)")])
        }
    }

    func testRejectsBrokenGroupOrUntrustedSourceBeforeRendering() throws {
        #if SWIFT_PACKAGE
        let path = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Core/Beijing.json")
        #else
        let path = try XCTUnwrap(Bundle.main.url(forResource: "Beijing", withExtension: "json"))
        #endif
        let raw = try String(contentsOf: path, encoding: .utf8)
        let trails = try Guidebook.bundled()
        for (key, value) in [("https://", "http://"), ("\"s2\"", "\"s3\""),
                             ("\"alternative\":\"s21\"", "\"alternative\":\"unknown\""),
                             ("\"time\":\"20:00\"", "\"time\":\"25:99\"")] {
            XCTAssertTrue(raw.contains(key))
            let bad = raw.replacingOccurrences(of: key, with: value)
            XCTAssertThrowsError(try CityGuide.decode(Data(bad.utf8), trails: trails))
        }
    }

    func testReorderingMovingAndChangingDateResetOnlyAffectedChecks() throws {
        var trip = CityTrip()
        trip.append(["s2", "s2", "s1", "s6"], to: 1)
        trip.append(["s2", "b25"], to: 2)
        trip.select(1)
        trip.shift("s2", by: -1)
        trip.shift("s2", by: 1)
        trip.shift("s2", by: Int.max)
        XCTAssertEqual(trip.currentIDs, ["s1", "s2", "s6"])
        trip.toggleReview("s2")
        trip.toggleReview("s1")
        trip.move("s2", to: 2)
        XCTAssertEqual(trip.currentIDs, ["b25", "s2"])
        XCTAssertEqual(trip.reviewed, ["s1"])
        trip.toggleFavorite("s2")
        trip.toggleVisit("s2", at: .distantPast)
        trip.remove("s2")
        XCTAssertTrue(trip.favorites.contains("s2"))
        XCTAssertEqual(trip.visits["s2"], .distantPast)
        XCTAssertNil(trip.day(of: "s2"))
        trip.setStart(Date())
        XCTAssertTrue(trip.reviewed.isEmpty)
        trip.select(9)
        trip.append(["b11"], to: -1)
        trip.toggleReview("s2")
        XCTAssertEqual(trip.current, 2)
        XCTAssertEqual(trip.count, 3)
        XCTAssertTrue(trip.isValid)
    }

    func testBeijingTimeZoneClosuresAndBookingDatesAcrossYearBoundary() throws {
        let city = try guide()
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-17T16:02:00Z"))
        let sundayUTC = try XCTUnwrap(ISO8601DateFormatter().date(from: "2027-01-03T16:02:00Z"))
        var trip = CityTrip()
        let palace = try XCTUnwrap(city.place("s2"))
        XCTAssertNil(trip.reminder(palace, on: 1, now: now))
        trip.setStart(sundayUTC)
        XCTAssertEqual(trip.date(1).map(CityTrip.label), "2027 年 1 月 4 日 · 周一")
        let monday = try XCTUnwrap(trip.reminder(palace, on: 1, now: now))
        XCTAssertTrue(monday.contains("周一闭馆"))
        XCTAssertTrue(monday.contains("2026 年 12 月 28 日 · 周一 20:00"))
        let tuesday = try XCTUnwrap(trip.reminder(palace, on: 2, now: now))
        XCTAssertFalse(tuesday.contains("闭馆"))
        XCTAssertTrue(tuesday.contains("12 月 29 日"))
        let planetarium = try XCTUnwrap(city.place("s20"))
        XCTAssertTrue(try XCTUnwrap(trip.reminder(planetarium, on: 2, now: now)).contains("周二闭馆"))
        let temple = try XCTUnwrap(city.place("s1"))
        XCTAssertTrue(try XCTUnwrap(trip.reminder(temple, on: 1, now: now)).contains("部分区域"))
        XCTAssertNil(trip.date(0))
        XCTAssertNil(trip.date(8))
        XCTAssertTrue(try XCTUnwrap(trip.reminder(palace, on: 2, now: sundayUTC)).contains("已到参考预约期"))
    }

    func testDaySummaryDoesNotShareBookmarksVisitsOrChecks() throws {
        let city = try guide()
        var trip = CityTrip()
        trip.append(["s2", "m2"], to: 1)
        trip.append(["b31", "b24"], to: 2)
        trip.toggleVisit("b7")
        trip.toggleFavorite("b35")
        trip.toggleReview("s2")
        XCTAssertNotNil(trip.caution(in: city))
        let output = trip.summary(in: city)
        XCTAssertTrue(output.contains("第 1 天"))
        XCTAssertTrue(output.contains("故宫博物院"))
        XCTAssertTrue(output.contains("17:00"))
        XCTAssertTrue(output.contains("第 2 天"))
        XCTAssertFalse(output.contains("古北水镇"))
        XCTAssertFalse(output.contains("银锭桥"))
        XCTAssertFalse(output.contains("已核对"))
    }

    @MainActor
    func testLegacyPassportPersistsBeijingTripWithoutSwitchingQuanzhou() async throws {
        let guide = try Guidebook.bundled()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        var legacy = Passport()
        legacy[guide.first].checkIn("clock", in: guide.first, at: .distantPast)
        let bytes = try JSONEncoder().encode(legacy)
        XCTAssertFalse(String(decoding: bytes, as: UTF8.self).contains("beijing"))
        try bytes.write(to: file)
        let store = try TravelStore(guide: guide, url: file)
        XCTAssertEqual(store.trip, CityTrip())
        store.updateTrip { $0.append(["missing"], to: 1) }
        XCTAssertEqual(try Data(contentsOf: file), bytes)
        store.updateTrip { plan in
            plan.append(["s2", "s21"], to: 3)
            plan.toggleReview("s2")
            plan.toggleVisit("s21")
            plan.toggleFavorite("b1")
        }
        let next = try TravelStore(guide: guide, url: file)
        XCTAssertEqual(store.trip, next.trip)
        XCTAssertEqual(next.trail.cityID, "quanzhou")
        XCTAssertEqual(next.passport[guide.first], legacy[guide.first])
        try Data("{}".utf8).write(to: file)
        next.updateTrip { $0.move("s2", to: 1) }
        XCTAssertEqual(next.storage, .changedElsewhere)
        XCTAssertEqual(try Data(contentsOf: file), Data("{}".utf8))
    }
}

#if canImport(UIKit) && !SWIFT_PACKAGE
import UIKit

final class GuideArtworkTests: XCTestCase {
    @MainActor
    func testCitySelectionArtworkIsInAppBundle() async throws {
        let city = try CityGuide.bundled(trails: Guidebook.bundled())
        let assets = Set(city.places.compactMap(\.image) + (city.themes + city.plans).map(\.image))
        for name in assets {
            XCTAssertNotNil(UIImage(named: name), name)
        }
    }
}
#endif
