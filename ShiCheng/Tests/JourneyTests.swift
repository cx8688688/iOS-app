import XCTest
@testable import ShiCheng

final class JourneyTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_797_315_400)

    func testEntireWalkWorksWithoutClues() throws {
        let trail = try Guidebook.bundled().first
        var progress = Journey()
        XCTAssertEqual(progress.mode, .stroll)
        XCTAssertEqual(progress.current(in: trail).id, "clock")
        for stop in trail.stops {
            XCTAssertFalse(progress.isComplete(trail))
            XCTAssertTrue(progress.checkIn(stop.id, in: trail, at: start))
        }
        XCTAssertTrue(progress.responses.isEmpty)
        XCTAssertTrue(progress.isComplete(trail))
        XCTAssertEqual(progress.minutesLeft(in: trail), 0)
    }

    func testStartingAtEndWrapsToFirstMissingStation() throws {
        let trail = try Guidebook.bundled().first
        var progress = Journey()
        progress.select("temple", in: trail)
        XCTAssertEqual(progress.current(in: trail).id, "temple")
        XCTAssertTrue(progress.checkIn("temple", in: trail, at: start))
        XCTAssertEqual(progress.current(in: trail).id, "clock")
        progress.checkIn("west", in: trail, at: start.addingTimeInterval(15))
        XCTAssertEqual(progress.current(in: trail).id, "clock")
        XCTAssertFalse(progress.isComplete(trail))
        XCTAssertNil(progress.next(in: trail, after: "clock"))
        progress.checkIn("clock", in: trail, at: start.addingTimeInterval(50))
        XCTAssertTrue(progress.isComplete(trail))
        XCTAssertEqual(progress.visited(in: trail).map(\.id), ["temple", "west", "clock"])
    }

    func testAllSixOrdersAwardExactlyOneCompleteRoute() throws {
        let t = try Guidebook.bundled().first
        for first in t.stops {
            for second in t.stops where first.id != second.id {
                var progress = Journey()
                for (i, stop) in [first, second].enumerated() {
                    XCTAssertTrue(progress.checkIn(stop.id, in: t, at: start))
                    XCTAssertFalse(progress.checkIn(stop.id, in: t, at: start.addingTimeInterval(30)))
                    XCTAssertEqual(progress.visits.count, i + 1)
                    XCTAssertFalse(progress.isComplete(t))
                }
                let last = progress.current(in: t)
                XCTAssertFalse([first.id, second.id].contains(last.id))
                progress.checkIn(last.id, in: t, at: start)
                XCTAssertTrue(progress.isComplete(t))
                XCTAssertNil(progress.next(in: t))
            }
        }
    }

    func testReplayingTapPreservesDateNoteAndCurrentStop() throws {
        let t = try Guidebook.bundled().first
        var p = Journey()
        p.checkIn("clock", in: t, at: start)
        XCTAssertTrue(p.saveNote("树影", at: "clock"))
        let copy = p
        XCTAssertFalse(p.checkIn("clock", in: t, at: .distantFuture))
        XCTAssertEqual(copy, p)
        XCTAssertEqual(p.current(in: t).id, "west")
    }

    func testWrongAnswerIsOptionalAndCanBeChanged() throws {
        let t = try Guidebook.bundled().first
        let q = try XCTUnwrap(t.first.question)
        var p = Journey()
        p.mode = .clues
        p.respond(.choice("hour"), at: "clock", in: t)
        XCTAssertNotEqual(p.responses["clock"]?.value, q.answer)
        XCTAssertEqual(p.memory(at: t.first), t.first.site.caption)
        p.respond(.choice("second"), at: "clock", in: t)
        XCTAssertEqual(p.responses["clock"]?.value, q.answer)
        XCTAssertEqual(p.memory(at: t.first), q.explanation)
        XCTAssertTrue(p.visits.isEmpty)
        p.respond(.skipped, at: "clock", in: t)
        XCTAssertNil(p.responses["clock"]?.value)
        p.respond(.revealed, at: "clock", in: t)
        XCTAssertEqual(p.memory(at: t.first), q.explanation)
        p.respond(nil, at: "clock", in: t)
        XCTAssertTrue(p.responses.isEmpty)
    }

    func testSkippingEveryActivityLeavesAllStopsAvailable() throws {
        let t = try Guidebook.bundled().first
        var p = Journey()
        p.mode = .clues
        for stop in t.stops {
            p.respond(.skipped, at: stop.id, in: t)
            XCTAssertEqual(p.responses[stop.id], .skipped)
            p.checkIn(stop.id, in: t, at: start)
        }
        XCTAssertTrue(p.isComplete(t))
    }

    func testChangingSnackUpdatesMemoryButNotPastVisit() throws {
        let t = try Guidebook.bundled().first
        let street = try XCTUnwrap(t.stop("west"))
        var p = Journey()
        p.respond(.choice("runbing"), at: street.id, in: t)
        p.checkIn("west", in: t, at: start)
        XCTAssertEqual(p.taste(at: street)?.image, "runbing")
        p.respond(.choice("cake"), at: "west", in: t)
        XCTAssertEqual(p.taste(at: street)?.image, "cake")
        XCTAssertTrue(p.memory(at: street).contains("满煎糕"))
        XCTAssertEqual(p.visits.count, 1)
        XCTAssertEqual(p.visits["west"]?.date, start)
        p.respond(.skipped, at: "west", in: t)
        XCTAssertNil(p.taste(at: street))
    }

    func testSavedPlacesAndSnacksAreIndependent() throws {
        let t = try Guidebook.bundled().first
        var p = Journey()
        p.toggleSaved("west", in: t)
        p.toggleSaved("runbing", in: t)
        p.toggleSaved("cake", in: t)
        XCTAssertEqual(p.favorites(in: t).map(\.id), ["cake", "runbing", "west"])
        p.toggleSaved("runbing", in: t)
        p.toggleSaved("unknown", in: t)
        XCTAssertEqual(p.saved, ["cake", "west"])
        XCTAssertTrue(p.visits.isEmpty)
        XCTAssertNil(p.currentID)
    }

    func testInvalidActionsDoNotChangeState() throws {
        let t = try Guidebook.bundled().first
        var p = Journey()
        p.select("missing", in: t)
        p.respond(.choice("cake"), at: "clock", in: t)
        p.respond(.choice("east"), at: "west", in: t)
        p.respond(.revealed, at: "west", in: t)
        p.respond(.skipped, at: "missing", in: t)
        XCTAssertFalse(p.checkIn("runbing", in: t, at: start))
        XCTAssertFalse(p.saveNote("提前写", at: "west"))
        p.undoCheckIn("clock")
        XCTAssertEqual(p, Journey())
    }

    func testNoteCountsGraphemesAndRejectsOversizeInput() throws {
        let t = try Guidebook.bundled().first
        var p = Journey()
        p.checkIn("west", in: t, at: start)
        let text = String(repeating: "👩🏽‍🎨", count: Visit.noteLimit)
        XCTAssertTrue(p.saveNote(text, at: "west"))
        XCTAssertFalse(p.saveNote(text + "泉", at: "west"))
        XCTAssertEqual(p.visits["west"]?.note, text)
        XCTAssertTrue(p.saveNote(" \n巷口，风很轻。\n ", at: "west"))
        XCTAssertEqual(p.visits["west"]?.note, "巷口，风很轻。")
    }

    func testUndoRelocksBadgeAndPreservesSavedPlaces() throws {
        let t = try Guidebook.bundled().first
        var p = Journey()
        for site in t.stops { p.checkIn(site.id, in: t, at: start) }
        p.toggleSaved("clock", in: t)
        p.undoCheckIn("clock")
        XCTAssertFalse(p.isComplete(t))
        XCTAssertEqual(p.current(in: t).id, "clock")
        XCTAssertEqual(p.minutesLeft(in: t), 15)
        XCTAssertEqual(p.saved, ["clock"])
        p.checkIn("clock", in: t, at: start.addingTimeInterval(240))
        XCTAssertTrue(p.isComplete(t))
    }

    func testPaceAdjustsEntireScheduleAndRemainingTime() throws {
        let t = try Guidebook.bundled().first
        XCTAssertEqual(Pace.allCases.map { $0.minutes(in: t) }, [60, 90, 120])
        var p = Journey()
        p.checkIn("clock", in: t, at: start)
        p.pace = .quick
        XCTAssertEqual(p.minutesLeft(in: t), 50)
        p.pace = .slow
        XCTAssertEqual(p.minutesLeft(in: t), 100)
        XCTAssertEqual(p.visits.count, 1)
    }
}
