import XCTest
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
}
