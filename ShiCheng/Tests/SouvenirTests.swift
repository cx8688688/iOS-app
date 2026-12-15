import XCTest
@testable import ShiCheng

final class SouvenirTests: XCTestCase {
    func testTicketRequiresEveryStopButNoQuizOrPurchase() throws {
        let t = try Guidebook.bundled().first
        var p = Journey()
        for stop in t.stops {
            XCTAssertNil(Souvenir(trail: t, journey: p))
            p.checkIn(stop.id, in: t, at: .distantPast)
        }
        let ticket = try XCTUnwrap(Souvenir(trail: t, journey: p))
        XCTAssertEqual(ticket.stops, ["钟楼", "西街", "开元寺"])
        XCTAssertTrue(ticket.tastes.isEmpty)
        XCTAssertEqual(ticket.badgeName, "双塔晴日")
        p.undoCheckIn("temple")
        XCTAssertNil(Souvenir(trail: t, journey: p))
    }

    func testChangeOfTasteUpdatesOnlyPublicChoice() throws {
        let t = try Guidebook.bundled().first
        var p = Journey()
        for stop in t.stops { p.checkIn(stop.id, in: t, at: .distantPast) }
        p.respond(.choice("cake"), at: "west", in: t)
        XCTAssertEqual(Souvenir(trail: t, journey: p)?.tastes, ["满煎糕"])
        p.respond(.choice("runbing"), at: "west", in: t)
        XCTAssertEqual(Souvenir(trail: t, journey: p)?.tastes, ["西街润饼"])
    }

    func testDatesNotesFavoritesAndAnswersDoNotEnterTicket() throws {
        let t = try Guidebook.bundled().first
        var first = Journey()
        var second = Journey()
        for stop in t.stops {
            first.checkIn(stop.id, in: t, at: .distantPast)
            second.checkIn(stop.id, in: t, at: .distantFuture)
            second.saveNote("私人手记", at: stop.id)
            second.toggleSaved(stop.id, in: t)
        }
        second.respond(.choice("second"), at: "clock", in: t)
        XCTAssertNotEqual(first, second)
        let ticket = try XCTUnwrap(Souvenir(trail: t, journey: second))
        XCTAssertEqual(Souvenir(trail: t, journey: first), ticket)
        XCTAssertFalse(String(describing: ticket).contains("私人手记"))
    }
}
