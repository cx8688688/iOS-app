import XCTest
@testable import ShiCheng

final class OutingTests: XCTestCase {
    func testAllThreeRoutesCarryDistinctWork() throws {
        let guide = try Guidebook.bundled()
        let routes = guide.routes(in: "quanzhou")
        XCTAssertEqual(routes.map(\.theme), [.classic, .photo, .taste])
        XCTAssertEqual(routes.map(\.duration), [90, 75, 105])
        XCTAssertEqual(Set(routes.map(\.badge)).count, 3)
        XCTAssertEqual(routes.flatMap(\.spots).count, 11)
        XCTAssertEqual(routes.flatMap(\.stops).compactMap(\.question).count, 8)
        for trail in routes {
            XCTAssertEqual(trail.highlights.count, 2)
            XCTAssertEqual(Set(trail.fan).count, trail.fan.count)
            XCTAssertTrue(trail.stops.allSatisfy { !$0.backup.isEmpty && !$0.photoTip.isEmpty })
        }
        XCTAssertEqual(guide.directory(in: "quanzhou", query: "金鱼巷", category: nil).count, 2)
        XCTAssertEqual(guide.directory(in: "quanzhou", query: "MianXianHu", category: .food).first?.places.first?.id, "thread")
        XCTAssertTrue(guide.directory(in: "elsewhere", query: "", category: nil).isEmpty)
    }

    func testBudgetMaximizesCountThenPace() throws {
        let t = try Guidebook.bundled().first
        let j = Journey()
        for (minutes, count, pace) in [(35, 2, Pace.quick), (60, 3, .quick), (89, 3, .quick),
                                       (90, 3, .easy), (120, 3, .slow)] {
            let plan = try XCTUnwrap(Outing.suggest(in: t, journey: j, budget: minutes, buffer: 0))
            XCTAssertEqual(plan.stopIDs.count, count)
            XCTAssertEqual(plan.pace, pace)
        }
        let plan = try XCTUnwrap(Outing.suggest(in: t, journey: j, budget: 60, buffer: 15))
        XCTAssertEqual(plan.stopIDs, ["clock", "west"])
        XCTAssertEqual(plan.minutes(in: t), 35)
        XCTAssertEqual(plan.buffer, 15)
    }

    func testAllBudgetsRespectCapacityAndSkipVisited() throws {
        for t in try Guidebook.bundled().trails {
            for bits in 0..<8 {
                for start in t.stops {
                    var j = Journey()
                    for (i, stop) in t.stops.enumerated() where bits & (1 << i) != 0 {
                        j.checkIn(stop.id, in: t, at: .distantPast)
                    }
                    j.select(start.id, in: t)
                    let pending = t.stops.filter { j.visits[$0.id] == nil }
                    let tail = pending.dropFirst(pending.firstIndex { $0.id == start.id } ?? 0)
                    for budget in stride(from: 15, through: 240, by: 5) {
                        for buffer in [0, 15] {
                            var available = budget - buffer
                            var expected: [String] = []
                            for stop in tail {
                                available -= Pace.quick.minutes(at: stop)
                                if available < 0 { break }
                                expected.append(stop.id)
                            }
                            let plan = Outing.suggest(in: t, journey: j, budget: budget, buffer: buffer)
                            XCTAssertEqual(plan?.stopIDs ?? [], expected)
                            if let plan {
                                XCTAssertTrue(plan.valid(for: t))
                                XCTAssertLessThanOrEqual(plan.minutes(in: t) + buffer, budget)
                            }
                        }
                    }
                }
            }
        }
    }

    func testFinishPriorityRespectsAllBudgetsAndKeepsRouteOrder() throws {
        for trail in try Guidebook.bundled().trails {
            for bits in 0..<8 {
                for start in trail.stops {
                    var journey = Journey()
                    for (i, stop) in trail.stops.enumerated() where bits & (1 << i) != 0 {
                        journey.checkIn(stop.id, in: trail, at: .distantPast)
                    }
                    journey.select(start.id, in: trail)
                    let open = trail.stops.filter { journey.visits[$0.id] == nil }
                    let upcoming = open.dropFirst(open.firstIndex { $0.id == start.id } ?? 0)
                    for budget in stride(from: 15, through: 240, by: 5) {
                        for buffer in [0, 15] {
                            let plan = Outing.suggest(in: trail, journey: journey, budget: budget,
                                                      buffer: buffer, preferFinish: true)
                            var expected = [String]()
                            var cost = 0
                            for stop in upcoming.reversed() {
                                cost += Pace.quick.minutes(at: stop)
                                if cost + buffer > budget { break }
                                expected.insert(stop.id, at: 0)
                            }
                            XCTAssertEqual(plan?.stopIDs ?? [], expected)
                            guard let plan else { continue }
                            XCTAssertEqual(plan.stopIDs.last, upcoming.last?.id)
                            XCTAssertLessThanOrEqual(plan.minutes(in: trail) + buffer, budget)
                            var copy = journey
                            copy.apply(plan, in: trail)
                            XCTAssertEqual(copy.currentID, expected.first)
                            XCTAssertEqual(copy.activeOuting(in: trail), plan)
                        }
                    }
                }
            }
        }
    }

    func testFinishPriorityChangesMeetingPointAndRecalculatesTime() throws {
        let trail = try Guidebook.bundled().first
        var journey = Journey()
        let plan = try XCTUnwrap(Outing.suggest(in: trail, journey: journey, budget: 65, buffer: 15, preferFinish: true))
        XCTAssertEqual(plan.stopIDs, ["west", "temple"])
        XCTAssertEqual(plan.minutes(in: trail), 50)
        journey.apply(plan, in: trail)
        XCTAssertEqual(journey.current(in: trail).id, "west")
        XCTAssertNil(journey.previousStop(before: trail.stops[1], in: trail))
        XCTAssertEqual(journey.previousStop(before: trail.stops[2], in: trail)?.id, "west")
        let card = Invitation(trail: trail, pace: journey.pace, outing: plan)
        XCTAssertEqual(card.legs.map(\.title), ["西街", "开元寺双塔"])
        XCTAssertTrue(journey.checkIn("west", in: trail, at: .distantPast))
        XCTAssertFalse(journey.checkIn("west", in: trail, at: .distantFuture))
        XCTAssertEqual(plan.budgetLeft(in: trail, journey: journey), 40)
        let copy = try JSONDecoder().decode(Journey.self, from: JSONEncoder().encode(journey))
        XCTAssertEqual(copy.activeOuting(in: trail), plan)
        XCTAssertEqual(copy.activeOuting(in: trail)?.preferFinish, true)
        journey.undoCheckIn("west")
        XCTAssertEqual(plan.budgetLeft(in: trail, journey: journey), 65)
        journey.checkIn("west", in: trail, at: .distantPast)
        journey.checkIn("temple", in: trail, at: .distantPast)
        XCTAssertEqual(journey.current(in: trail).id, "clock")
        XCTAssertNil(journey.activeOuting(in: trail))
        XCTAssertNil(Souvenir(trail: trail, journey: journey))
    }

    func testMapSkipsPlacesOutsideTheActivePlan() throws {
        let trail = try Guidebook.bundled().first
        var journey = Journey()
        journey.checkIn("west", in: trail, at: .distantPast)
        journey.select("clock", in: trail)
        let plan = try XCTUnwrap(Outing.suggest(in: trail, journey: journey, budget: 60, buffer: 0))
        journey.apply(plan, in: trail)
        XCTAssertEqual(plan.stopIDs, ["clock", "temple"])
        XCTAssertEqual(journey.previousStop(before: trail.stops[2], in: trail)?.id, "clock")
        journey.useFullRoute(pace: .easy)
        XCTAssertEqual(journey.previousStop(before: trail.stops[2], in: trail)?.id, "west")
    }

    @MainActor
    func testOnlyValidCrossRoutePlanSwitchesTheSavedJourney() async throws {
        let guide = try Guidebook.bundled()
        let target = guide.trails[1]
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Passport.json")
        let store = try TravelStore(guide: guide, url: url)
        let stale = try XCTUnwrap(Outing.suggest(in: target, journey: Journey(), budget: 90, buffer: 0))
        store.visitPlace(target.stops[1].site, on: target)
        store.selectTrail(guide.first.id)
        store.start(stale)
        XCTAssertEqual(store.trail.id, guide.first.id)
        let plan = try XCTUnwrap(Outing.suggest(in: target, journey: store.passport[target],
                                               budget: 30, buffer: 0, preferFinish: true))
        store.start(plan)
        let restored = try TravelStore(guide: guide, url: url)
        XCTAssertEqual(restored.trail.id, target.id)
        XCTAssertEqual(restored.stop.id, "wenmiao")
        XCTAssertEqual(restored.journey.activeOuting(in: target), plan)
        XCTAssertEqual(restored.journey.visits.count, 0)
    }

    func testInsufficientTimeAndInvalidInputsGiveNoPlan() throws {
        let t = try Guidebook.bundled().first
        var j = Journey()
        j.select("temple", in: t)
        for (budget, buffer) in [(15, 0), (15, 15), (40, -1), (40, 30), (241, 0), (Int.max, 0), (0, 0)] {
            XCTAssertNil(Outing.suggest(in: t, journey: j, budget: budget, buffer: buffer))
        }
        for stop in t.stops { j.checkIn(stop.id, in: t, at: .distantPast) }
        XCTAssertNil(Outing.suggest(in: t, journey: j, budget: 90, buffer: 0))
    }

    func testShortOutingNeverAwardsAnUnfinishedBadge() throws {
        let t = try Guidebook.bundled().first
        var j = Journey()
        let segment = try XCTUnwrap(Outing.suggest(in: t, journey: j, budget: 60, buffer: 15))
        j.apply(segment, in: t)
        XCTAssertEqual(j.current(in: t).id, "clock")
        XCTAssertFalse(segment.isLast("clock", in: t, journey: j))
        XCTAssertTrue(j.checkIn("clock", in: t, at: .distantPast))
        XCTAssertEqual(segment.minutes(in: t, excluding: j), 25)
        XCTAssertNil(j.next(in: t, after: "west"))
        XCTAssertTrue(segment.isLast("west", in: t, journey: j))
        XCTAssertTrue(j.checkIn("west", in: t, at: .distantPast))
        XCTAssertNil(j.outing)
        XCTAssertFalse(j.isComplete(t))
        XCTAssertNil(Souvenir(trail: t, journey: j))
        XCTAssertEqual(j.current(in: t).id, "temple")
        j.checkIn("temple", in: t, at: .distantPast)
        XCTAssertNotNil(Souvenir(trail: t, journey: j))
    }

    func testChangeOfStartOrPaceAndUndoCanLeaveAShortPlan() throws {
        let t = try Guidebook.bundled().first
        var j = Journey()
        let plan = try XCTUnwrap(Outing.suggest(in: t, journey: j, budget: 35, buffer: 0))
        j.apply(plan, in: t)
        j.select("west", in: t)
        XCTAssertEqual(j.activeOuting(in: t), plan)
        j.select("temple", in: t)
        XCTAssertNil(j.outing)
        XCTAssertEqual(Outing.suggest(in: t, journey: j, budget: 120, buffer: 0)?.stopIDs, ["temple"])
        j.select("clock", in: t)
        j.apply(plan, in: t)
        j.useFullRoute(pace: .slow)
        XCTAssertNil(j.outing)
        XCTAssertEqual(j.pace, .slow)
        j.checkIn("temple", in: t, at: .distantPast)
        j.apply(plan, in: t)
        XCTAssertNotNil(j.outing)
        j.undoCheckIn("temple")
        XCTAssertNil(j.outing)
    }

    func testWrongRouteOrStalePlanIsIgnored() throws {
        let guide = try Guidebook.bundled()
        let t = guide.first
        var j = Journey()
        let plan = try XCTUnwrap(Outing.suggest(in: t, journey: j, budget: 45, buffer: 0))
        j.apply(plan, in: guide.trails[1])
        XCTAssertEqual(j, Journey())
        j.checkIn("clock", in: t, at: .distantPast)
        j.apply(plan, in: t)
        XCTAssertNil(j.outing)
        XCTAssertEqual(j.current(in: t).id, "west")
        for ids in [["clock", "clock"], ["west", "clock"], ["gone"], []] {
            let bad = Outing(trailID: t.id, stopIDs: ids, pace: .quick, budget: 45, buffer: 0)
            XCTAssertFalse(bad.valid(for: t))
        }
    }

    func testOriginalPassportDecodesWithoutOutingAndSurvivesUpgrade() throws {
        let guide = try Guidebook.bundled()
        let old = #"{"version":1,"trailID":"quanzhou.old-town","journeys":{"quanzhou.old-town":{"currentID":"west","mode":"clues","pace":"slow","visits":{"clock":{"note":"旧版手记","date":1400}},"responses":{"clock":{"choice":{"_0":"second"}}},"saved":["runbing"]}}}"#
        var passport = try JSONDecoder().decode(Passport.self, from: Data(old.utf8))
        let t = passport.selected(in: guide)
        XCTAssertNil(passport[t].outing)
        XCTAssertEqual(passport[t].responses["clock"], .choice("second"))
        XCTAssertEqual(passport[t].saved, ["runbing"])
        let plan = try XCTUnwrap(Outing.suggest(in: t, journey: passport[t], budget: 45, buffer: 0))
        passport[t].apply(plan, in: t)
        passport.select(guide.trails[2].id, in: guide)
        let restored = try JSONDecoder().decode(Passport.self, from: JSONEncoder().encode(passport))
        XCTAssertEqual(restored[t].activeOuting(in: t), plan)
        XCTAssertEqual(restored[t].visits["clock"]?.note, "旧版手记")
        XCTAssertEqual(restored[guide.trails[2]], Journey())
    }

    func testInvitationContainsOnlyRequestedPublicLegs() throws {
        let trail = try Guidebook.bundled().first
        var j = Journey()
        let plan = try XCTUnwrap(Outing.suggest(in: trail, journey: j, budget: 60, buffer: 15))
        j.apply(plan, in: trail)
        let card = Invitation(trail: trail, pace: j.pace, outing: j.activeOuting(in: trail))
        XCTAssertEqual(card.legs.map(\.title), ["泉州钟楼", "西街"])
        XCTAssertEqual(card.minutes, 35)
        j.checkIn("clock", in: trail, at: .distantFuture)
        j.saveNote("不要公开", at: "clock")
        j.respond(.choice("cake"), at: "west", in: trail)
        XCTAssertEqual(card, Invitation(trail: trail, pace: j.pace, outing: j.activeOuting(in: trail)))
        XCTAssertFalse(String(describing: card).contains("不要公开"))
        XCTAssertFalse(String(describing: card).contains("满煎糕"))
        XCTAssertEqual(Invitation(trail: trail, pace: .easy, outing: nil).minutes, 90)
    }

    @MainActor
    func testFavoriteAcrossRoutesDoesNotSwitchUntilVisit() async throws {
        let guide = try Guidebook.bundled()
        let store = try TravelStore(guide: guide, url: nil)
        let t = guide.trails[1], other = guide.trails[2]
        store.toggleFavorite(t.stops[1].site, on: t)
        store.toggleFavorite(other.stops[1].site, on: other)
        XCTAssertEqual(store.trail.id, guide.featured.id)
        XCTAssertEqual(guide.favorites(in: store.passport).map(\.id), [t.id, other.id])
        store.toggleFavorite(other.stops[1].site, on: other)
        XCTAssertEqual(guide.favorites(in: store.passport).map(\.id), [t.id])
        store.visitPlace(t.stops[1].site, on: t)
        XCTAssertEqual(store.trail.id, t.id)
        XCTAssertEqual(store.stop.id, "fishlane")
    }

    func testEachBadgeIsEarnedAndRevokedIndependently() throws {
        let guide = try Guidebook.bundled()
        var passport = Passport()
        for (index, t) in guide.trails.enumerated() {
            for stop in t.stops.reversed() {
                passport[t].checkIn(stop.id, in: t, at: .distantPast)
            }
            XCTAssertEqual(passport.completed(in: guide.trails), index + 1)
            XCTAssertEqual(Souvenir(trail: t, journey: passport[t])?.badge, t.badge)
        }
        passport[guide.trails[1]].undoCheckIn("fishlane")
        XCTAssertEqual(passport.completed(in: guide.trails), guide.trails.count - 1)
        XCTAssertEqual(passport.completed(in: guide.routes(in: "beijing")), 3)
        XCTAssertEqual(passport.completed(in: guide.routes(in: "quanzhou")), 2)
        XCTAssertTrue(passport[guide.trails[2]].isComplete(guide.trails[2]))
    }
}
