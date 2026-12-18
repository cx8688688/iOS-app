import XCTest
@testable import ShiCheng

final class CityGuideTests: XCTestCase {
    private func guide() throws -> CityGuide {
        try CityGuide.bundled(trails: Guidebook.bundled())
    }

    func testCatalogKeepsBothOfficialDirectoriesAndLocalFinds() throws {
        let city = try guide()
        XCTAssertEqual(city.places.count, 481)
        XCTAssertEqual(Set(city.places.map(\.name)).count, 481)
        XCTAssertEqual(city.places.filter { $0.id.hasPrefix("s") }.count, 205)
        XCTAssertEqual(city.places.filter { $0.has("博物馆") }.count >= 203, true)
        XCTAssertEqual(city.places.filter { $0.id.hasPrefix("m") }.count, 176)
        XCTAssertEqual(city.places.filter { $0.id.hasPrefix("b") }.count, 100)
        XCTAssertEqual(city.places.compactMap(\.ticket).count, 209)
        XCTAssertEqual(Set(city.places.map(\.district)), Set(CityGuide.districts))
        XCTAssertEqual(Set(city.places.map(\.kind)), Set(CityGuide.kinds))
        XCTAssertEqual(city.places.compactMap(\.walk).count, 9)
        XCTAssertEqual(city.themes.count, 14)
        XCTAssertEqual(city.plans.count, 15)
        XCTAssertEqual(city.tips.count, 9)
    }

    func testScenicListingsStaySeparateFromBookingsAndCityVenues() throws {
        let city = try guide()
        let listed = city.search(filters: ["A级景区"])
        XCTAssertEqual(listed.count, 198)
        XCTAssertEqual(Set(listed.compactMap { $0.listing?.name }).count, 198)
        for (query, expected) in [("北京5A景区", 10), ("4a", 66), ("3A级景区", 100), ("２Ａ", 21), ("1A", 1)] {
            XCTAssertEqual(city.search(query).count, expected, query)
        }
        XCTAssertEqual(listed.filter { $0.listing?.url == nil }.count, 197)
        XCTAssertEqual(city.search("北京云蒙山风景区").first?.listing?.url?.host, "www.bjmy.gov.cn")
        XCTAssertEqual(city.search("云蒙山长城遗址公园").first?.listing?.grade, "2A")
        let highlights = listed.filter { ["5A", "4A"].contains($0.listing?.grade ?? "") }
        XCTAssertEqual(highlights.count, 76)
        XCTAssertTrue(highlights.allSatisfy { $0.ticket != nil && $0.arrival != nil })
        XCTAssertTrue(city.places.filter { $0.kind == "乐园亲子" }.allSatisfy { $0.ticket != nil })
        XCTAssertEqual(city.place("s30")?.mode, "限期免票")
        XCTAssertFalse(city.search(filters: ["免费"]).contains { $0.id == "s30" })
        let first = city.search(filters: ["5A景区"])
        XCTAssertEqual(Set(first.map(\.id)), ["s1","s2","s3","s4","s5","s6","s7","s8","s9","s10"])
        XCTAssertTrue(first.contains { $0.ticket?.free == true })
        XCTAssertTrue(first.contains { $0.ticket?.reserved == true })
        XCTAssertEqual(city.search("北京百花山旅游景区").first?.district, "房山区")
        XCTAssertEqual(city.search("百花山自然风景区").first?.district, "门头沟区")
        XCTAssertEqual(city.search("顺义区奥林匹克水上公园").first?.id, "s52")
        XCTAssertEqual(city.place("s4")?.listing?.grade, "5A")
        XCTAssertNil(city.place("s54")?.listing)
        let cancellation = try XCTUnwrap(city.place("s54")?.ticket?.url)
        XCTAssertEqual(cancellation.host, "whlyj.beijing.gov.cn")
        XCTAssertEqual(cancellation.lastPathComponent, "t20260826_4837878.html")
        XCTAssertTrue(city.search("糖耳朵").contains { $0.id == "b11" })
        XCTAssertEqual(city.search("清华大学艺术博物馆东门").first?.id, "m134")
        XCTAssertEqual(city.place("m134")?.ticket?.closed, 1)
    }

    func testNamesDistrictsPinyinAndAccurateFreeFilter() throws {
        let city = try guide()
        XCTAssertEqual(city.search("  GŪGÔNG  ").first?.id, "s2")
        XCTAssertEqual(city.search("古代中国 东城").first?.id, "m2")
        XCTAssertEqual(city.search("大裤衩").first?.id, "b24")
        XCTAssertEqual(city.search("mutianyu changcheng").first?.id, "s9")
        XCTAssertEqual(city.search("cuandixia").first?.id, "s123")
        XCTAssertEqual(city.search("shichahai").first?.id, "b6")
        XCTAssertEqual(city.search("juyongguan changcheng 门票").first?.id, "s55")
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

    func testEntryEvidenceGateDirectionsAndSimilarPlaceNames() throws {
        let city = try guide()
        XCTAssertEqual(city.places.compactMap(\.freeUnit).count, 134)
        XCTAssertEqual(city.places.compactMap(\.address).count, city.places.count)
        let scenic = city.places.filter { $0.id.hasPrefix("s") }
        XCTAssertEqual(scenic.compactMap(\.arrival).count, 205)
        XCTAssertEqual(city.places.compactMap(\.arrival).count, 258)
        XCTAssertTrue(city.places.allSatisfy { $0.ticket != nil || $0.entry != nil || $0.freeUnit != nil })
        XCTAssertTrue(city.places.allSatisfy { $0.freeUnit?.name.contains("...") != true })
        XCTAssertEqual(city.search("北京故宫怎么买票").first?.id, "s2")
        XCTAssertEqual(city.search("颐和园东宫门").first?.id, "s6")
        XCTAssertEqual(city.search("北京市挂甲峪").first?.id, "s164")
        XCTAssertEqual(city.place("s164")?.source.lastPathComponent, "117276")
        XCTAssertEqual(city.place("s164")?.district, "平谷区")
        XCTAssertEqual(city.search("北京市东长安街16号").first?.id, "m2")
        XCTAssertEqual(city.search("北京云汇网球博物馆").first?.id, "m170")
        XCTAssertEqual(city.place("s142")?.mode, "展馆免费")
        XCTAssertEqual(city.place("s142")?.freeUnit?.name, "北京莱恩堡葡萄酒文化博物馆")
        XCTAssertTrue(city.search(filters: ["免费"]).contains { $0.id == "m93" })
        XCTAssertFalse(city.search(filters: ["免费"]).contains { $0.id == "m112" })
        XCTAssertEqual(city.place("s110")?.mode, "门票参考")
        XCTAssertTrue(city.search(filters: ["需预约"]).contains { $0.id == "m104" })
        let palace = try XCTUnwrap(city.place("s2")?.entranceURL)
        let q = URLComponents(url: palace, resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(palace.host, "maps.apple.com")
        XCTAssertEqual(q, [URLQueryItem(name: "q", value: "北京市 午门")])
        XCTAssertNil(city.place("m15")?.entranceURL)
        let coach = try XCTUnwrap(city.place("s9")?.entranceURL)
        XCTAssertFalse(coach.absoluteString.removingPercentEncoding?.contains("怀柔区") == true)
    }

    func testSameDayWarningsStartAtBeijingMidnightAndRespectExistingTickets() throws {
        let city = try guide()
        let instant = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-17T16:00:00Z"))
        let palace = try XCTUnwrap(city.place("s2"))
        let justBefore = instant.addingTimeInterval(-1)
        let calendar = city.bookingOrder(on: instant.addingTimeInterval(7 * 86400), now: instant)
        XCTAssertEqual(calendar.count, 13)
        XCTAssertEqual(calendar.first?.id, "s2")
        XCTAssertEqual(calendar.last?.id, "s3")
        XCTAssertTrue(CityTrip.bookingNote(palace, visit: instant, now: justBefore).contains("查余票"))
        let today = CityTrip.bookingNote(palace, visit: instant, now: instant)
        XCTAssertTrue(today.contains("不售当日票"))
        XCTAssertFalse(today.contains("查余票"))
        XCTAssertEqual(city.places.compactMap { $0.ticket?.sameDay }.count, 6)
        var trip = CityTrip()
        trip.append(["m2", "s2", "b2"], to: 1)
        trip.setStart(instant)
        XCTAssertEqual(trip.bookingChecks(in: city, now: instant).filter(\.conflict).map(\.id), ["s2", "b2"])
        trip.toggleReview("s2")
        XCTAssertEqual(trip.bookingChecks(in: city, now: instant).filter(\.conflict).map(\.id), ["b2"])
        let choice = try XCTUnwrap(city.themes.first { $0.title == "今天没预约" })
        XCTAssertEqual(choice.ids.count, 12)
        XCTAssertTrue(city.items(choice.ids).allSatisfy { !$0.has("需预约") })
        XCTAssertNil(city.place("m25")?.ticket?.lead)
        XCTAssertEqual(city.place("m53")?.ticket?.time, "17:00")
        XCTAssertEqual(city.place("m53")?.arrival?.gate, "正阳门箭楼北门")
        let notice = try XCTUnwrap(city.place("b33")?.notice)
        XCTAssertFalse(notice.affects(instant))
        XCTAssertTrue(notice.affects(instant.addingTimeInterval(86400)))
        XCTAssertFalse(notice.affects(instant.addingTimeInterval(3 * 86400)))
    }

    func testBookingAgendaPrioritizesClosuresThenReleaseDateAndTime() throws {
        let city = try guide()
        var trip = CityTrip()
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-17T16:02:00Z"))
        let start = try XCTUnwrap(ISO8601DateFormatter().date(from: "2027-01-04T02:02:00Z"))
        trip.append(["m173", "b6"], to: 1)
        trip.append(["s17", "s3"], to: 2)
        trip.append(["s2", "m2", "m104"], to: 3)
        XCTAssertTrue(trip.bookingChecks(in: city, now: now).isEmpty)
        trip.setStart(start)
        let agenda = trip.bookingChecks(in: city, now: now)
        XCTAssertEqual(agenda.map(\.id), ["m173", "s17", "s3", "m2", "s2", "m104"])
        XCTAssertEqual(agenda.filter(\.conflict).map(\.day), [1, 2])
        XCTAssertTrue(try XCTUnwrap(agenda.first).message.contains("周一闭馆"))
        XCTAssertTrue(try XCTUnwrap(agenda.last).message.contains("向场馆核实"))
        XCTAssertTrue(try XCTUnwrap(agenda.first { $0.id == "s17" }).message.contains("周二闭馆"))
        trip.toggleReview("s2")
        trip.toggleReview("s17")
        XCTAssertEqual(trip.bookingChecks(in: city, now: now).map(\.id), ["m173", "s3", "m2", "m104"])
        trip.move("s2", to: 1)
        XCTAssertTrue(trip.bookingChecks(in: city, now: now).contains { $0.id == "s2" && $0.conflict })
        XCTAssertTrue(trip.bookingChecks(in: city, now: start.addingTimeInterval(5 * 86400)).isEmpty)
    }

    func testOpeningNoticesRespectVisitDatesAndDoNotCloseTheWholeParkForBoats() throws {
        let city = try guide()
        let format = ISO8601DateFormatter()
        let start = try XCTUnwrap(format.date(from: "2026-11-01T16:00:00Z"))
        let end = try XCTUnwrap(format.date(from: "2027-03-31T15:59:59Z"))
        let gallery = try XCTUnwrap(city.place("s75"))
        let limited = try XCTUnwrap(gallery.notice)
        XCTAssertTrue(limited.affects(nil))
        XCTAssertFalse(limited.affects(start.addingTimeInterval(-1)))
        XCTAssertTrue(limited.affects(start))
        XCTAssertTrue(limited.affects(end))
        XCTAssertFalse(limited.affects(end.addingTimeInterval(1)))
        let lake = try XCTUnwrap(city.place("s65"))
        let boats = try XCTUnwrap(city.place("b6"))
        let included = city.search(filters: ["开放公告"])
        XCTAssertTrue(included.contains { $0.id == lake.id })
        XCTAssertTrue(included.contains { $0.id == boats.id })
        XCTAssertEqual(city.search("jinhaihu").first?.id, lake.id)
        XCTAssertEqual(city.search("金海湖 复开").first?.id, lake.id)
        XCTAssertFalse(try XCTUnwrap(boats.notice).affects(end))
        XCTAssertTrue(try XCTUnwrap(lake.notice).affects(end))
        var trip = CityTrip()
        trip.append([gallery.id, boats.id], to: 1)
        XCTAssertEqual(trip.reminder(gallery, on: 1), limited.title)
        trip.setStart(end)
        XCTAssertEqual(trip.bookingChecks(in: city, now: start).map(\.id), [gallery.id])
        XCTAssertTrue(trip.summary(in: city).contains(limited.detail))
        trip.toggleReview(gallery.id)
        XCTAssertTrue(trip.bookingChecks(in: city, now: start).isEmpty)
        trip.setStart(end.addingTimeInterval(1))
        XCTAssertNil(trip.reminder(gallery, on: 1, now: start))
        XCTAssertFalse(trip.summary(in: city).contains(limited.detail))
    }

    func testDistrictHighlightsAndDiscoveriesResolveInEveryDistrict() throws {
        let city = try guide()
        let discoveries = city.search(filters: ["找一找"])
        XCTAssertEqual(discoveries.count, 37)
        XCTAssertEqual(Set(discoveries.map(\.district)), Set(CityGuide.districts))
        XCTAssertEqual(city.search("千龙吐水").first?.id, "s2")
        XCTAssertTrue(try XCTUnwrap(city.place("s2")?.discovery).url.host == "www.dpm.org.cn")
        XCTAssertEqual(city.areas.map(\.name), CityGuide.districts)
        var total = 0
        for area in city.areas {
            let items = city.search(district: area.name)
            XCTAssertEqual(items.prefix(4).map(\.id), area.picks)
            XCTAssertEqual(items.count, Set(items.map(\.id)).count)
            XCTAssertTrue(items.allSatisfy { $0.district == area.name })
            XCTAssertFalse(city.search(district: area.name, filters: ["找一找"]).isEmpty)
            total += items.count
        }
        XCTAssertEqual(total, city.places.count)
        XCTAssertEqual(city.search("故宫", district: "西城区").first?.district, "西城区")
        XCTAssertEqual(city.search("海淀公园", district: "海淀区").first?.id, "b68")
    }

    func testTransfersFollowOrderedPairsAndOnlySendTwoPublicEndpoints() throws {
        let city = try guide()
        let palace = try XCTUnwrap(city.place("s2"))
        let hill = try XCTUnwrap(city.place("s21"))
        let standard = try XCTUnwrap(city.directions(from: palace, to: hill, unified: true))
        let route = try XCTUnwrap(URLComponents(url: standard, resolvingAgainstBaseURL: false))
        XCTAssertEqual(route.host, "maps.apple.com")
        XCTAssertEqual(route.path, "/directions")
        XCTAssertEqual(route.queryItems, [
            URLQueryItem(name: "source", value: "北京市 故宫博物院神武门"),
            URLQueryItem(name: "destination", value: "北京市 景山公园南门"),
            URLQueryItem(name: "mode", value: "walking")
        ])
        let legacy = try XCTUnwrap(city.directions(from: palace, to: hill, unified: false))
        XCTAssertEqual(URLComponents(url: legacy, resolvingAgainstBaseURL: false)?.queryItems?.map(\.name), ["saddr", "daddr", "dirflg"])
        XCTAssertNil(city.directions(from: hill, to: hill, unified: true))
        XCTAssertNil(city.transfer(from: hill, to: palace))
        let other = try XCTUnwrap(city.directions(from: hill, to: palace, unified: true))
        XCTAssertEqual(URLComponents(url: other, resolvingAgainstBaseURL: false)?.queryItems?.first?.value, hill.mapQuery)
        XCTAssertEqual(city.transfers.count, 32)
        for plan in city.plans {
            let points = city.items(plan.ids)
            for (from, to) in zip(points, points.dropFirst()) {
                let leg = try XCTUnwrap(city.transfer(from: from, to: to))
                XCTAssertEqual(city.directions(from: from, to: to, unified: true) == nil, leg.mode == .park)
            }
        }
        var trip = CityTrip()
        trip.append(["s2", "s21", "b4"], to: 1)
        XCTAssertNil(trip.caution(in: city))
        XCTAssertTrue(trip.summary(in: city).contains("从神武门出馆"))
        trip.shift("s2", by: 1)
        XCTAssertFalse(trip.summary(in: city).contains("从神武门出馆"))
        XCTAssertTrue(try XCTUnwrap(trip.caution(in: city)).contains("跨区"))
    }

    func testThemeChoicesAreSubsetOfDisplayedGuideAndHaveAdvice() throws {
        let city = try guide()
        XCTAssertTrue(city.plans.allSatisfy { $0.choices == nil })
        for group in city.themes {
            let choices = try XCTUnwrap(group.choices)
            XCTAssertEqual(choices.count, 3)
            XCTAssertEqual(Set(choices.map(\.id)).count, 3)
            for choice in choices {
                XCTAssertFalse(choice.tip.isEmpty)
                XCTAssertTrue((2...5).contains(choice.ids.count))
                XCTAssertTrue(Set(choice.ids).isSubset(of: group.ids))
                XCTAssertEqual(city.items(choice.ids).map(\.id), choice.ids)
            }
        }
        XCTAssertEqual(city.search("北京太古坊").first?.id, city.search("颐堤港").first?.id)
        XCTAssertEqual(city.search("INDIGO").first?.id, "b84")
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
        for (key, value) in [("\"from\":\"s2\",\"to\":\"s21\"", "\"from\":\"s2\",\"to\":\"s2\""),
                             ("\"picks\":[\"s2\"", "\"picks\":[\"s21\""),
                             ("\"gate\":\"午门\"", "\"gate\":\"\""),
                             ("https://wwj.beijing.gov.cn/bjww/362771/362773/", "http://invalid.example/"),
                             ("\"through\":\"2027-03-31\"", "\"through\":\"2026-10-31\""),
                             ("\"through\":\"2027-03-31\"", "\"through\":\"2027-02-30\""),
                             ("https://", "http://"), ("\"s2\"", "\"s3\""),
                             ("\"sameDay\":\"故宫", "\"sameDay\":\"\",\"note\":\"故宫"),
                             ("\"grade\":\"5A\"", "\"grade\":\"6A\""),
                             ("\"alternative\":\"s21\"", "\"alternative\":\"unknown\""),
                             ("\"time\":\"20:00\"", "\"time\":\"25:99\"")] {
            XCTAssertTrue(raw.contains(key))
            let bad = raw.replacingOccurrences(of: key, with: value)
            XCTAssertThrowsError(try CityGuide.decode(Data(bad.utf8), trails: trails))
        }
    }

    func testReplacementPreservesOrderAndOtherDaysAndDiscardsOnlyOldReview() throws {
        let city = try guide()
        var trip = CityTrip()
        let palace = try XCTUnwrap(city.place("s2"))
        trip.append(["s21", "s2", "b4"], to: 1)
        trip.append(["s13"], to: 2)
        trip.select(1)
        ["s21", "s2", "s13"].forEach { trip.toggleReview($0) }
        trip.toggleVisit("s2", at: .distantPast)
        trip.toggleFavorite("s2")
        let choices = trip.replacements(for: palace, in: city).map(\.id)
        XCTAssertEqual(choices.first, "s19")
        XCTAssertEqual(Set(choices).count, choices.count)
        XCTAssertTrue(Set(choices).isDisjoint(with: ["s21", "s13", "b4", "s2"]))
        let original = trip
        for id in ["s21", "s13", "b4", "s2", "missing", "s10"] {
            XCTAssertFalse(trip.replace("s2", with: id, in: city))
            XCTAssertEqual(trip, original)
        }
        XCTAssertTrue(trip.replace("s2", with: "s19", in: city))
        XCTAssertFalse(trip.replace("s2", with: "s19", in: city))
        XCTAssertTrue(trip.isValid)
        XCTAssertEqual(trip.currentIDs, ["s21", "s19", "b4"])
        XCTAssertEqual(trip.days[2], ["s13"])
        XCTAssertEqual(trip.reviewed, ["s21", "s13"])
        XCTAssertEqual(trip.favorites, ["s2"])
        XCTAssertEqual(trip.visits["s2"], .distantPast)
        XCTAssertTrue(trip.replacements(for: palace, in: city).isEmpty)
        XCTAssertEqual(try JSONDecoder().decode(CityTrip.self, from: JSONEncoder().encode(trip)), trip)
    }

    func testEveryScheduledDestinationOffersOnlyAvailableChoices() throws {
        let city = try guide()
        for place in city.places {
            var trip = CityTrip()
            trip.append([place.id], to: 1)
            let choices = trip.replacements(for: place, in: city)
            XCTAssertFalse(choices.isEmpty, place.name)
            XCTAssertFalse(choices.contains { $0.id == place.id })
            if let ticket = place.ticket {
                XCTAssertEqual(choices.first?.id, ticket.alternative)
            } else {
                XCTAssertTrue(choices.allSatisfy { $0.district == place.district })
            }
            trip.append(choices.map(\.id), to: 7)
            XCTAssertTrue(trip.replacements(for: place, in: city).isEmpty)
        }
    }

    func testBookingCalculatorKeepsTheSameBeijingDayWithoutEditingTrip() throws {
        let city = try guide()
        let palace = try XCTUnwrap(city.place("s2"))
        let visit = try XCTUnwrap(CityTrip.calendar.date(from: DateComponents(year: 2030, month: 1, day: 7, hour: 23)))
        let earlier = try XCTUnwrap(CityTrip.calendar.date(byAdding: .day, value: -9, to: visit))
        let after = try XCTUnwrap(CityTrip.calendar.date(byAdding: .day, value: 1, to: visit))
        let note = CityTrip.bookingNote(palace, visit: visit, now: earlier)
        XCTAssertTrue(note.contains("通常周一闭馆"))
        XCTAssertTrue(note.contains("2029 年 12 月 31 日 · 周一 20:00"))
        var trip = CityTrip()
        trip.setStart(visit)
        XCTAssertEqual(trip.reminder(palace, on: 1, now: earlier), note)
        XCTAssertTrue(CityTrip.bookingNote(palace, visit: visit, now: visit).contains("不售当日票"))
        XCTAssertTrue(CityTrip.bookingNote(palace, visit: visit, now: after).contains("参观日已过"))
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
