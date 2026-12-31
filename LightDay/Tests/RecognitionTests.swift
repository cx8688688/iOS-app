import XCTest
#if !SWIFT_PACKAGE
import ImageIO
import UniformTypeIdentifiers
#endif
@testable import LightDay

final class RecognitionTests: XCTestCase {
    private func reply(_ content: String) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["choices": [["message": ["content": content]]]])
    }

    func testAddressValidationAndKeyIsolation() throws {
        let first = try AIEndpoint("https://EXAMPLE.org:443/v1/")
        XCTAssertEqual(first.url.absoluteString, "https://example.org/v1/chat/completions")
        XCTAssertEqual(first, try AIEndpoint(first.url.absoluteString))
        XCTAssertNotEqual(first.account, try AIEndpoint("https://example.org/v2").account)
        for bad in ["http://example.org", "https://name:pw@example.org", "https://example.org?k=a",
                    "https://example.org/#key", "https://example.org/a/../b", "https://example.org/%2e%2e/",
                    "https://ex ample.org", "https://", ""] {
            XCTAssertThrowsError(try AIEndpoint(bad))
        }
    }

    func testPayloadContainsOnlyProvidedInputsAndTask() throws {
        let endpoint = try AIEndpoint("https://example.org/v1")
        let request = MealRequest(text: "一碗米饭", photo: nil, model: "text", endpoint: endpoint)
        let data = try request.body()
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(json.keys), Set(["model", "temperature", "stream", "messages"]))
        let messages = try XCTUnwrap(json["messages"] as? [[String: String]])
        XCTAssertEqual(messages.count, 2)
        XCTAssertEqual(messages.last?["content"], request.text)
        XCTAssertThrowsError(try MealRequest(text: "", photo: nil, model: "text", endpoint: endpoint).body())
        XCTAssertThrowsError(try MealRequest(text: "饭", photo: Data(count: 2_000_001), model: "vision", endpoint: endpoint).body())
    }

    func testOptionalNutrientsAndUncertaintiesArePreserved() throws {
        let result = try MealEstimate.parse(reply(#"{"items":[{"name":" 鸡蛋 ","portion":"1个","kcal":72,"fat_g":null}],"uncertainties":["份量不明"]}"#))
        XCTAssertEqual(result.foods.first?.name, "鸡蛋")
        XCTAssertNil(result.foods.first?.fat)
        XCTAssertEqual(result.warnings, ["份量不明"])
        XCTAssertEqual(result.summaryText, "鸡蛋 1个 · 72 千卡")
    }

    func testThinkTagsAndWrappedJSONAreParsedCleanly() throws {
        let wrapped = """
        <think>先估算米饭和鸡蛋的热量。</think>
        好的，以下是估算结果：
        ```json
        {"items":[{"name":"米饭","portion":"100克","kcal":116},{"name":"鸡蛋","portion":"1个","kcal":72}],"uncertainties":[]}
        ```
        """
        let result = try MealEstimate.parse(reply(wrapped))
        XCTAssertEqual(result.foods.count, 2)
        XCTAssertEqual(result.totalKcal, 188)
        XCTAssertEqual(result.summaryText, "米饭等 2 项 · 共 188 千卡")
    }

    func testPhotoRequestHasOnlyCurrentImageAndText() throws {
        let endpoint = try AIEndpoint("https://example.org/v1")
        let request = MealRequest(text: "汤剩一半", photo: Data([1, 2, 3]), model: "vision", endpoint: endpoint)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: request.body()) as? [String: Any])
        let messages = try XCTUnwrap(body["messages"] as? [[String: Any]])
        let parts = try XCTUnwrap(messages.last?["content"] as? [[String: Any]])
        XCTAssertEqual(parts.count, 2)
        XCTAssertEqual(parts.first?["text"] as? String, request.text)
        XCTAssertEqual((parts.last?["image_url"] as? [String: String])?["url"], "data:image/jpeg;base64,AQID")
    }

    func testInvalidOrPartialResponseRejectedAsAWhole() throws {
        for content in ["invalid", #"{ "items":[] }"#, #"{"items":[{"name":"鸡蛋"}]}"#,
                        #"{"items":[{"name":"米饭","kcal":true}]}"#, #"{"items":[{"name":"  ","kcal":180}]}"#,
                        #"{"items":[{"name":"鸡蛋","kcal":70},{"name":"油","kcal":-10}]}"#,
                        #"{"items":[{"name":"鸡蛋","kcal":50,"fat_g":-1}]}"#] {
            XCTAssertThrowsError(try MealEstimate.parse(reply(content)))
        }
    }

    func testGramExampleAndLibraryRoundTrip() throws {
        let result = try XCTUnwrap(MealEstimate.fromLibrary(MealEstimate.gramExample))
        XCTAssertEqual(result.foods.map(\.name), ["米饭（熟）", "鸡蛋"])
        XCTAssertEqual(result.foods.map(\.kcal), [174, 69.5])
        XCTAssertNil(result.foods[0].protein)
        XCTAssertFalse(result.warnings.isEmpty)
        XCTAssertEqual(result.foods.compactMap { FoodRow($0).food }, result.foods)
        let reverse = try XCTUnwrap(MealEstimate.fromLibrary(" 150G 熟米饭 + 50 克鸡蛋\n番茄 115.5g "))
        XCTAssertEqual(reverse.foods.map(\.kcal), [174, 69.5, 26.6])
        let fitness = try XCTUnwrap(MealEstimate.fromLibrary("鸡胸肉 150 克，牛奶 250g，燕麦 40 克"))
        XCTAssertEqual(fitness.foods.map(\.name), ["鸡胸肉", "全脂鲜牛奶", "燕麦片"])
        XCTAssertEqual(fitness.foods.map(\.kcal), [177, 162.5, 150.8])
        for ingredient in Ingredient.library {
            let match = try XCTUnwrap(MealEstimate.fromLibrary(ingredient.name + "100克"), ingredient.name)
            XCTAssertEqual(match.foods.first?.kcal, ingredient.kcal)
        }
    }

    func testLibraryNeverDropsAnUnmatchedFoodOrGuessesAPortion() {
        for invalid in ["", "米饭", "米饭2碗", "米饭 0 克", "生米 100 克", "-20g 苹果", "苹果 3001 克",
                        "米饭 125 克，炒菜", "米饭100g 和鸡蛋50g", "米饭100g + 鸡蛋", "100克米饭50克",
                        "鸡蛋 1.002 g", "米饭100克，", "米饭 100g，未知 100g",
                        Array(repeating: "鸡蛋1克", count: 41).joined(separator: "、")] {
            XCTAssertNil(MealEstimate.fromLibrary(invalid), invalid)
        }
    }

    func testGeneratedOutputBounds() throws {
        let item = Food(name: "餐", portion: "", kcal: 8_000)
        XCTAssertThrowsError(try MealEstimate.checked([], warnings: []))
        XCTAssertThrowsError(try MealEstimate.checked([item, item, item], warnings: []))
        XCTAssertThrowsError(try MealEstimate.checked([item], warnings: [String(repeating: "字", count: 301)]))
        XCTAssertThrowsError(try MealEstimate.checked([Food(name: "餐", portion: "", kcal: .infinity)], warnings: []))
    }

    #if !SWIFT_PACKAGE
    func testBuiltInBowlAndPhotosHaveNoCaptureMetadataAfterPreparation() async throws {
        let sample = try MealInput.photo.sample(bowl: AIImagePreparation.sampleBowl)
        let jpeg = try XCTUnwrap(sample.photo)
        XCTAssertLessThanOrEqual(jpeg.count, AIImagePreparation.maximumBytes)
        let source = try XCTUnwrap(CGImageSourceCreateWithData(jpeg as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        let tagged = NSMutableData()
        let target = try XCTUnwrap(CGImageDestinationCreateWithData(tagged, UTType.jpeg.identifier as CFString, 1, nil))
        let properties = [
            kCGImagePropertyExifDictionary: [kCGImagePropertyExifUserComment: "synthetic"],
            kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 1.0, kCGImagePropertyGPSLatitudeRef: "N"] as [CFString: Any]
        ] as [CFString: Any]
        CGImageDestinationAddImage(target, image, properties as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(target))
        let before = try XCTUnwrap(CGImageSourceCreateWithData(tagged, nil))
        let original = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(before, 0, nil) as? [CFString: Any])
        XCTAssertNotNil(original[kCGImagePropertyGPSDictionary])
        let clean = try await AIImagePreparation.jpeg(from: tagged as Data)
        let output = try XCTUnwrap(CGImageSourceCreateWithData(clean as CFData, nil))
        let actual = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(output, 0, nil) as? [CFString: Any])
        XCTAssertNil(actual[kCGImagePropertyGPSDictionary])
        let exif = actual[kCGImagePropertyExifDictionary] as? [CFString: Any]
        XCTAssertNil(exif?[kCGImagePropertyExifUserComment])
        XCTAssertLessThanOrEqual(clean.count, AIImagePreparation.maximumBytes)
        XCTAssertLessThanOrEqual(try XCTUnwrap(actual[kCGImagePropertyPixelWidth] as? Int), AIImagePreparation.maximumSide)
        do {
            _ = try await AIImagePreparation.jpeg(from: Data([1, 2]))
            XCTFail("Corrupt input must be rejected")
        } catch {
            XCTAssertTrue(error is AIImagePreparation.ImageError)
        }
    }

    func testOnDeviceAvailabilityAndFoodMapping() throws {
        for status: AppleMealSupport in [.olderSystem, .ineligible, .disabled, .preparing, .language, .unavailable] {
            XCTAssertFalse(status.supports(photo: false))
            XCTAssertFalse(status.supports(photo: true))
            XCTAssertFalse(status.detail.isEmpty)
        }
        XCTAssertTrue(AppleMealSupport.ready(images: false).textAvailable)
        XCTAssertFalse(AppleMealSupport.ready(images: false).supports(photo: true))
        XCTAssertTrue(AppleMealSupport.ready(images: true).supports(photo: true))
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let apple = AppleFoodResult(name: " 鸡蛋 ", portion: " 50 克 ", kcal: 70,
                                        proteinGrams: nil, carbsGrams: nil, fatGrams: nil)
            let result = try AppleMealResult(items: [apple], uncertainties: ["需确认份量"]).estimate()
            XCTAssertEqual(result.foods.first?.name, "鸡蛋")
            XCTAssertEqual(result.foods.first?.portion, "50 克")
            XCTAssertNil(result.foods.first?.fat)
            XCTAssertEqual(result.warnings, ["需确认份量"])
            XCTAssertThrowsError(try AppleMealResult(items: [], uncertainties: []).estimate())
        }
        #endif
    }
    #endif

    func testPreviousMealUsesCalendarOrderAndCreatesAnIndependentDraft() throws {
        let today = Day()
        let food = Food(name: "鸡蛋", portion: "50 克", kcal: 69.5, protein: 6.6)
        let previous = Meal(day: today.adding(-2), minute: 510, type: .breakfast, foods: [food],
                            note: "私人备注", sourceText: "原始识别文字", uncertainties: ["仅本次"], menuID: UUID())
        var diary = Diary()
        diary.set(previous)
        diary.set(Meal(day: today.adding(-2), minute: 460, type: .breakfast, foods: [food]))
        diary.set(Meal(day: today.adding(-4), minute: 530, type: .breakfast, foods: [food]))
        diary.set(Meal(day: today.adding(-1), minute: 690, type: .lunch, foods: [food]))
        diary.set(Meal(day: today.adding(1), minute: 480, type: .breakfast, foods: [food]))
        XCTAssertNil(diary.previousMeal(.dinner, before: today))
        XCTAssertNil(diary.previousMeal(.breakfast, before: today.adding(-4)))
        let found = try XCTUnwrap(diary.previousMeal(.breakfast, before: today))
        XCTAssertEqual(found, previous)
        let copy = found.repeated(on: today, now: today.date)
        XCTAssertTrue(diary.entries(today).isEmpty)
        XCTAssertNotEqual(copy.id, previous.id)
        XCTAssertNotEqual(copy.foods[0].id, previous.foods[0].id)
        XCTAssertEqual(copy.foods[0].protein, food.protein)
        XCTAssertEqual(copy.kcal, previous.kcal)
        XCTAssertEqual(copy.type, .breakfast)
        XCTAssertEqual(copy.minute, 720)
        XCTAssertEqual(copy.note, "")
        XCTAssertEqual(copy.sourceText, "")
        XCTAssertTrue(copy.uncertainties.isEmpty)
        XCTAssertNil(copy.menuID)
        diary.set(copy)
        diary.set(copy)
        XCTAssertEqual(diary.entries(today), [copy])
        XCTAssertEqual(diary.previousMeal(.breakfast, before: today), previous)
        try diary.validated()
    }
}
