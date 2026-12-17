import XCTest
@testable import ShiCheng

final class SouvenirTests: XCTestCase {
    func testPhotoChoicesAreOptionalOrderedAndSeparateFromNotes() throws {
        let route = try XCTUnwrap(Guidebook.bundled().trail("beijing.lakeside"))
        var log = Journey()
        log.respond(.choice("red"), at: "yandai", in: route)
        XCTAssertTrue(log.responses.isEmpty)
        for stop in route.stops.reversed() { log.checkIn(stop.id, in: route, at: .distantPast) }
        XCTAssertEqual(Souvenir(trail: route, journey: log)?.line, route.tagline)
        log.respond(.choice("hills"), at: "yinding", in: route)
        log.respond(.choice("shadow"), at: "gulou", in: route)
        log.respond(.choice("window"), at: "yandai", in: route)
        log.saveNote("私人内容", at: "yandai")
        let restored = try JSONDecoder().decode(Journey.self, from: JSONEncoder().encode(log))
        let ticket = try XCTUnwrap(Souvenir(trail: route, journey: restored))
        XCTAssertEqual(ticket.line, "树影过墙 · 窗格花影 · 远山剪影")
        XCTAssertFalse(String(describing: ticket).contains("私人内容"))
        XCTAssertEqual(restored.memory(at: route.first), "我的镜头 · 树影过墙")
        log.respond(nil, at: "yandai", in: route)
        XCTAssertEqual(Souvenir(trail: route, journey: log)?.line, "树影过墙 · 远山剪影")
    }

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

#if canImport(UIKit) && !SWIFT_PACKAGE
import UIKit
import ImageIO
import UniformTypeIdentifiers

final class PosterTests: XCTestCase {
    @MainActor
    func testInvitationsAndTicketsRenderForEveryRoute() async throws {
        for trail in try Guidebook.bundled().trails {
            let card = Invitation(trail: trail, pace: Journey().pace, outing: nil)
            let invite = try XCTUnwrap(card.poster())
            let invitePNG = try png(invite)
            save(invitePNG, title: trail.city + trail.theme.title + "邀请卡")
            var log = Journey()
            for stop in trail.stops {
                if let frame = stop.frames?.first { log.respond(.choice(frame.id), at: stop.id, in: trail) }
                log.checkIn(stop.id, in: trail, at: .distantPast)
            }
            let ticket = try XCTUnwrap(Souvenir(trail: trail, journey: log))
            let before = try png(XCTUnwrap(ticket.poster()))
            save(before, title: trail.city + trail.theme.title + "纪念票")
            XCTAssertNotEqual(before, invitePNG)
            log.saveNote("私人手记只留在本机", at: trail.first.id)
            let changed = try XCTUnwrap(Souvenir(trail: trail, journey: log))
            let after = try png(XCTUnwrap(changed.poster()))
            XCTAssertEqual(before, after)
        }
    }

    @MainActor
    func testRotatedPhotoIsDownsampledAndDoesNotPassMetadataToTicket() async throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 2400, height: 1200), format: format).image { ctx in
            UIColor.orange.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 2400, height: 1200))
        }
        let data = NSMutableData()
        let dest = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        let properties: [CFString: Any] = [
            kCGImagePropertyOrientation: 6,
            kCGImagePropertyGPSDictionary: [
                kCGImagePropertyGPSLatitude: 1.25, kCGImagePropertyGPSLatitudeRef: "N",
                kCGImagePropertyGPSLongitude: 2.5, kCGImagePropertyGPSLongitudeRef: "E"
            ] as [CFString: Any],
            kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: "2001:02:03 04:05:06"]
        ]
        CGImageDestinationAddImage(dest, try XCTUnwrap(photo.cgImage), properties as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        let original = try metadata(data as Data)
        XCTAssertNotNil(original[kCGImagePropertyGPSDictionary])
        let exif = try XCTUnwrap(original[kCGImagePropertyExifDictionary] as? [CFString: Any])
        XCTAssertNotNil(exif[kCGImagePropertyExifDateTimeOriginal])
        let loaded = await PostcardScreen.thumbnail(data as Data)
        let cover = try XCTUnwrap(loaded)
        XCTAssertEqual(cover.width, 900)
        XCTAssertEqual(cover.height, 1800)
        let trail = try Guidebook.bundled().first
        var log = Journey()
        for stop in trail.stops { log.checkIn(stop.id, in: trail, at: .distantPast) }
        let ticket = try XCTUnwrap(Souvenir(trail: trail, journey: log))
        let originalPNG = try png(XCTUnwrap(ticket.poster()))
        let changedPNG = try png(XCTUnwrap(ticket.poster(photo: UIImage(cgImage: cover))))
        XCTAssertNotEqual(originalPNG, changedPNG)
        let exported = try metadata(changedPNG)
        XCTAssertNil(exported[kCGImagePropertyGPSDictionary])
        let exportedExif = exported[kCGImagePropertyExifDictionary] as? [CFString: Any]
        XCTAssertNil(exportedExif?[kCGImagePropertyExifDateTimeOriginal])
        XCTAssertEqual(try png(XCTUnwrap(ticket.poster())), originalPNG)
    }

    @MainActor
    func testInvalidAndOversizedImagesCannotReplaceCover() async throws {
        let broken = await PostcardScreen.thumbnail(Data([0, 1, 2]))
        XCTAssertNil(broken)
        let source = try XCTUnwrap(UIImage(named: "clock")?.pngData())
        let valid = await PostcardScreen.thumbnail(source)
        XCTAssertNotNil(valid)
        var oversized = source
        oversized.append(Data(repeating: 0, count: 32 * 1024 * 1024 + 1 - source.count))
        let result = await PostcardScreen.thumbnail(oversized)
        XCTAssertNil(result)
    }

    private func metadata(_ data: Data) throws -> [CFString: Any] {
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        return try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
    }

    @MainActor
    private func png(_ image: UIImage) throws -> Data {
        let bitmap = try XCTUnwrap(image.cgImage)
        XCTAssertEqual(bitmap.width, 1080)
        XCTAssertEqual(bitmap.height, 1440)
        return try XCTUnwrap(image.pngData())
    }

    private func save(_ data: Data, title: String) {
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: UTType.png.identifier)
        attachment.name = title
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
#endif
