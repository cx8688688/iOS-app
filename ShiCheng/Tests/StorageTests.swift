import XCTest
@testable import ShiCheng

final class StorageTests: XCTestCase {
    private var folder: URL!
    private var url: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("ShiCheng-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        url = folder.appendingPathComponent("Passport.json")
    }

    override func tearDownWithError() throws {
        if let folder { try FileManager.default.removeItem(at: folder) }
    }

    func testNewInstallDoesNotWriteUntilEdited() throws {
        var file = PassportFile(url: url)
        XCTAssertEqual(try file.load(), Passport())
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    @MainActor
    func testImplicitQuanzhouPassportSurvivesBeijingSwitchAndReopen() async throws {
        let guide = try Guidebook.bundled()
        var existing = Passport()
        existing[guide.first].checkIn("clock", in: guide.first, at: .distantPast)
        existing[guide.first].saveNote("留在泉州", at: "clock")
        existing[guide.first].toggleSaved("cake", in: guide.first)
        XCTAssertNil(existing.trailID)
        let bytes = try JSONEncoder().encode(existing)
        let location = try XCTUnwrap(url)
        try bytes.write(to: location)
        let store = try TravelStore(guide: guide, url: location)
        XCTAssertEqual(store.stop.id, "west")
        XCTAssertEqual(try Data(contentsOf: location), bytes)
        store.selectTrail("beijing.roofline")
        store.change { $0.checkIn("corner", in: $1, at: .distantPast) }
        let restored = try TravelStore(guide: guide, url: location)
        XCTAssertEqual(restored.stop.id, "shenwu")
        XCTAssertNil(restored.journey.visits["clock"])
        XCTAssertEqual(restored.passport[guide.first], existing[guide.first])
        restored.selectTrail(guide.first.id)
        XCTAssertEqual(restored.stop.id, "west")
        XCTAssertEqual(restored.journey.visits["clock"]?.note, "留在泉州")
    }

    func testUnopenedStoreCannotReplaceExistingData() throws {
        let bytes = Data("原有内容".utf8)
        try bytes.write(to: url)
        var file = PassportFile(url: url)
        XCTAssertThrowsError(try file.save(Passport())) { error in
            XCTAssertEqual(error as? PassportFile.Issue, .notLoaded)
        }
        XCTAssertEqual(try Data(contentsOf: url), bytes)
    }

    func testEverySettingAndEntrySurvivesRelaunch() throws {
        let guide = try Guidebook.bundled()
        let t = guide.first
        var file = PassportFile(url: url)
        var passport = try file.load()
        passport.select(t.id, in: guide)
        passport[t].pace = .slow
        passport[t].mode = .clues
        passport[t].toggleSaved("runbing", in: t)
        passport[t].respond(.choice("cake"), at: "west", in: t)
        passport[t].respond(.skipped, at: "clock", in: t)
        passport[t].respond(.revealed, at: "temple", in: t)
        passport[t].checkIn("west", in: t, at: Date(timeIntervalSince1970: 1_795_689_600.375))
        passport[t].saveNote("泉州的花🌺", at: "west")
        try file.save(passport)
        let data = try Data(contentsOf: url)
        try file.save(passport)
        XCTAssertEqual(try Data(contentsOf: url), data)
        var reopened = PassportFile(url: url)
        XCTAssertEqual(try reopened.load(), passport)
        let text = String(decoding: data, as: UTF8.self)
        for key in ["longitude", "latitude", "coordinates", "location", "mapNames", "story"] {
            XCTAssertFalse(text.contains(key))
        }
    }

    func testCorruptAndNewerArchivesRemainUntouched() throws {
        for payload in ["not-json", "{\"version\":1}", "{\"version\":0}", "{\"version\":21,\"journeys\":{}}"] {
            let original = Data(payload.utf8)
            try original.write(to: url)
            var file = PassportFile(url: url)
            XCTAssertThrowsError(try file.load()) { error in
                let expected: PassportFile.Issue = payload.contains("21") ? .newerVersion : .unreadable
                XCTAssertEqual(error as? PassportFile.Issue, expected)
            }
            XCTAssertThrowsError(try file.save(Passport()))
            XCTAssertEqual(try Data(contentsOf: url), original)
        }
    }

    func testAnotherWriterAndDeletedFilesAreNotOverwritten() throws {
        var first = PassportFile(url: url)
        var second = PassportFile(url: url)
        let original = try first.load()
        let draft = try second.load()
        try first.save(original)
        let bytes = try Data(contentsOf: url)
        XCTAssertThrowsError(try second.save(draft)) { error in
            XCTAssertEqual(error as? PassportFile.Issue, .fileChanged)
        }
        XCTAssertEqual(try Data(contentsOf: url), bytes)
        try FileManager.default.removeItem(at: url)
        XCTAssertThrowsError(try first.save(original))
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testStorageFailureKeepsDraftAndRetryDoesNotDuplicate() async throws {
        let location = try XCTUnwrap(url)
        let guide = try Guidebook.bundled()
        try await MainActor.run {
            let store = try TravelStore(guide: guide, url: location)
            try FileManager.default.createDirectory(at: location, withIntermediateDirectories: false)
            store.change { journey, t in journey.checkIn("corner", in: t, at: .distantPast) }
            XCTAssertEqual(store.storage, .unsaved)
            XCTAssertEqual(store.journey.visits.count, 1)
            try FileManager.default.removeItem(at: location)
            store.save()
            store.save()
            XCTAssertEqual(store.storage, .ready)
            let reopened = try TravelStore(guide: guide, url: location)
            XCTAssertEqual(reopened.journey.visits.count, 1)
            XCTAssertEqual(reopened.stop.id, "shenwu")
        }
    }

    func testFailedNoteCannotLeakIntoUnrelatedSaveAfterDiscard() async throws {
        let location = try XCTUnwrap(url)
        let guide = try Guidebook.bundled()
        try await MainActor.run {
            let store = try TravelStore(guide: guide, url: location)
            store.selectTrail(guide.first.id)
            store.change { $0.checkIn("west", in: $1, at: .distantPast) }
            try store.commitNote("原始手记", at: "west")
            let bytes = try Data(contentsOf: location)
            let other = Data("文件被其他写入替换".utf8)
            try other.write(to: location)
            XCTAssertThrowsError(try store.commitNote("放弃的内容", at: "west"))
            XCTAssertEqual(store.journey.visits["west"]?.note, "原始手记")
            XCTAssertEqual(try Data(contentsOf: location), other)
            try bytes.write(to: location)
            store.change { $0.toggleSaved("cake", in: $1) }
            let reopened = try TravelStore(guide: guide, url: location)
            XCTAssertEqual(reopened.journey.saved, ["cake"])
            XCTAssertEqual(reopened.journey.visits["west"]?.note, "原始手记")
        }
    }

    func testRetryingNoteAndTemporaryMode() async throws {
        let location = try XCTUnwrap(url)
        let guide = try Guidebook.bundled()
        try await MainActor.run {
            let store = try TravelStore(guide: guide, url: location)
            store.selectTrail(guide.first.id)
            XCTAssertThrowsError(try store.commitNote("未到访", at: "clock"))
            store.change { $0.checkIn("clock", in: $1, at: .distantPast) }
            let bytes = try Data(contentsOf: location)
            try FileManager.default.removeItem(at: location)
            XCTAssertThrowsError(try store.commitNote("重试内容", at: "clock"))
            XCTAssertEqual(store.journey.visits["clock"]?.note, "")
            try bytes.write(to: location)
            try store.commitNote("重试内容", at: "clock")
            try store.commitNote("重试内容", at: "clock")
            let temp = try TravelStore(guide: guide, url: nil)
            temp.selectTrail(guide.first.id)
            temp.change { $0.checkIn("clock", in: $1, at: .distantPast) }
            try temp.commitNote("临时内容", at: "clock")
            XCTAssertEqual(temp.storage, .temporary)
            let disk = try TravelStore(guide: guide, url: location)
            XCTAssertEqual(disk.journey.visits.count, 1)
            XCTAssertEqual(disk.journey.visits["clock"]?.note, "重试内容")
        }
    }

    func testFoodActionSelectsStreetWithoutCheckingIn() async throws {
        let location = try XCTUnwrap(url)
        let guide = try Guidebook.bundled()
        try await MainActor.run {
            let store = try TravelStore(guide: guide, url: location)
            store.visitPlace(try XCTUnwrap(guide.first.spots.first { $0.id == "cake" }), on: guide.first)
            XCTAssertEqual(store.stop.id, "west")
            XCTAssertEqual(store.journey.taste(at: store.stop)?.id, "cake")
            XCTAssertTrue(store.journey.visits.isEmpty)
            let reopen = try TravelStore(guide: guide, url: location)
            XCTAssertEqual(store.journey, reopen.journey)
        }
    }

    func testTemporaryModeAndExternalChangePreserveDisk() async throws {
        let location = try XCTUnwrap(url)
        let guide = try Guidebook.bundled()
        try await MainActor.run {
            let store = try TravelStore(guide: guide, url: location)
            store.selectTrail(guide.first.id)
            let other = Data("外部内容".utf8)
            try other.write(to: location)
            store.change { journey, t in journey.toggleSaved("cake", in: t) }
            XCTAssertEqual(store.storage, .changedElsewhere)
            XCTAssertEqual(store.journey.saved, ["cake"])
            let temp = try TravelStore(guide: guide, url: nil)
            temp.visitPlace(guide.first.first.site, on: guide.first)
            XCTAssertEqual(temp.storage, .temporary)
            XCTAssertEqual(try Data(contentsOf: location), other)
        }
    }
}
