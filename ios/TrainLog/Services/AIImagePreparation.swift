import Foundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

enum AIImagePreparation {
    static let maximumSide = 1600
    static let maximumBytes = 2_000_000

    static func testTile() -> Data {
        let size = CGSize(width: 224, height: 224)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.85) { context in
            context.cgContext.setFillColor(UIColor.blue.cgColor)
            context.fill(CGRect(origin: .zero, size: size))
        }
    }

    enum ImageError: LocalizedError {
        case unreadable
        case tooLarge

        var errorDescription: String? {
            switch self {
            case .unreadable: return "无法读取这张图片，请重新选择或拍照。"
            case .tooLarge: return "压缩后图片仍超过 2 MB，请裁剪后重试。"
            }
        }
    }

    static func jpeg(from data: Data) async throws -> Data {
        try Task.checkCancellation()
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maximumSide,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw ImageError.unreadable
        }

        for quality in [0.8, 0.6, 0.4] {
            try Task.checkCancellation()
            let output = NSMutableData()
            guard let target = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else {
                throw ImageError.unreadable
            }
            let properties = [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary
            CGImageDestinationAddImage(target, thumbnail, properties)
            guard CGImageDestinationFinalize(target) else { throw ImageError.unreadable }
            if output.length <= maximumBytes { return output as Data }
        }
        throw ImageError.tooLarge
    }
}
