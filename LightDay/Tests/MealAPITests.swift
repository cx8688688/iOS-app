import XCTest
@testable import LightDay

private final class MealFixtureProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url, url.host == "fixture.invalid", request.httpMethod == "POST",
              request.value(forHTTPHeaderField: "Authorization") == "Bearer fixture",
              request.value(forHTTPHeaderField: "Content-Type") == "application/json",
              request.value(forHTTPHeaderField: "Cookie") == nil else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let scenario = url.pathComponents.dropFirst().first
        if scenario == "timeout" {
            client?.urlProtocol(self, didFailWithError: URLError(.timedOut))
            return
        }
        let status = scenario == "denied" ? 401 : 200
        let body: Data
        if scenario == "denied" || scenario == "html" {
            body = Data("<html>do-not-display</html>".utf8)
        } else {
            let content: String
            switch scenario {
            case "empty": content = #"{"items":[]}"#
            case "zero": content = #"{"items":[{"name":"米饭","kcal":0}]}"#
            default: content = #"{"items":[{"name":"米饭","kcal":116}]}"#
            }
            var message = ["content": content]
            if scenario == "refused" { message["refusal"] = "do-not-display" }
            let reason = scenario == "short" ? "length" : "stop"
            let choice: [String: Any] = ["message": message, "finish_reason": reason]
            body = (try? JSONSerialization.data(withJSONObject: ["choices": [choice]])) ?? Data()
        }
        let destination = scenario == "redirected" ? url.appendingPathComponent("other") : url
        let headers = scenario == "oversize" ? ["Content-Length": "1000001"] : [:]
        guard let response = HTTPURLResponse(url: destination, statusCode: status,
                                             httpVersion: "HTTP/1.1", headerFields: headers) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if scenario == "stream" {
            client?.urlProtocol(self, didLoad: Data(count: 1_000_001))
        } else {
            let half = body.count / 2
            client?.urlProtocol(self, didLoad: body.prefix(half))
            client?.urlProtocol(self, didLoad: body.suffix(body.count - half))
        }
        client?.urlProtocolDidFinishLoading(self)
    }
}

final class MealAPITests: XCTestCase {
    private func settings(_ scenario: String = "ok") -> MealAPISettings {
        MealAPISettings(address: "https://fixture.invalid/" + scenario, textModel: "text", visionModel: "vision")
    }

    private func isolatedSession() -> URLSessionConfiguration {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MealFixtureProtocol.self]
        return config
    }

    func testPresetURLsAndFixedSamplesAreIndependent() throws {
        let qwen = MealAPISettings.qwen
        XCTAssertEqual(try qwen.validated().url.absoluteString,
                       "https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions")
        let text = try qwen.sample(.text) { XCTFail("Text must never access the image"); return Data() }
        XCTAssertEqual(text.text, "熟米饭 100 克")
        XCTAssertEqual(text.model, qwen.textModel)
        XCTAssertNil(text.photo)
        let photo = try qwen.sample(.photo) { Data([42, 43, 44]) }
        XCTAssertEqual(photo.model, qwen.visionModel)
        XCTAssertEqual(photo.photo, Data([42, 43, 44]))
        let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: photo.body()) as? [String: Any])
        XCTAssertEqual(Set(payload.keys), ["messages", "temperature", "stream", "model"])
        let messages = try XCTUnwrap(payload["messages"] as? [[String: Any]])
        let parts = try XCTUnwrap(messages.last?["content"] as? [[String: Any]])
        XCTAssertEqual(parts.count, 2)
        XCTAssertEqual((parts.last?["image_url"] as? [String: String])?["url"], "data:image/jpeg;base64,Kiss")

        let deepSeek = try MealAPISettings.deepSeek.sample(.text) { Data() }
        XCTAssertEqual(deepSeek.endpoint.url.absoluteString, "https://api.deepseek.com/chat/completions")
        let deepBody = try XCTUnwrap(JSONSerialization.jsonObject(with: deepSeek.body()) as? [String: Any])
        XCTAssertEqual((deepBody["thinking"] as? [String: String])?["type"], "disabled")

        let siliconFlow = MealAPISettings.siliconFlow
        XCTAssertEqual(try siliconFlow.validated().url.absoluteString,
                       "https://api.siliconflow.cn/v1/chat/completions")
        let sfPhoto = try siliconFlow.sample(.photo) { Data([9, 8, 7]) }
        XCTAssertEqual(sfPhoto.model, siliconFlow.visionModel)
        XCTAssertEqual(sfPhoto.photo, Data([9, 8, 7]))
    }

    func testValidationAndSecretsStayBoundToTheDestination() throws {
        var profile = settings()
        let endpoint = try profile.validated()
        XCTAssertEqual(try MealAPISettings.key(typed: "  unsaved  ", endpoint: endpoint) { _ in
            XCTFail("Must not read a saved key when a new one was typed"); return ""
        }, "unsaved")
        XCTAssertEqual(try MealAPISettings.key(typed: "", endpoint: endpoint) { account in
            XCTAssertEqual(account, endpoint.account); return "saved"
        }, "saved")
        let other = try settings("elsewhere").validated()
        XCTAssertThrowsError(try MealAPISettings.key(typed: "", endpoint: other) {
            $0 == endpoint.account ? "saved" : ""
        })
        for invalid in ["  ", "Bearer token", "first\nsecond", "a b", "a\u{7F}", String(repeating: "a", count: 4097)] {
            XCTAssertThrowsError(try MealAPISettings.key(typed: invalid, endpoint: endpoint) { _ in
                XCTFail("Never fall back to stored keys on invalid input"); return "saved"
            })
        }
        for path in ["v1/responses", "v1/models", "v1/messages", "x\\other", "token=secret", "sk-example", "../v1"] {
            XCTAssertThrowsError(try AIEndpoint("https://fixture.invalid/" + path), path)
        }
        profile.visionModel = ""
        XCTAssertNoThrow(try profile.validated())
        XCTAssertThrowsError(try profile.request(text: "meal", photo: Data([1])))
        profile.textModel = ""
        XCTAssertThrowsError(try profile.validated())
        profile.visionModel = "vision"
        XCTAssertNoThrow(try profile.validated())
        XCTAssertThrowsError(try profile.request(text: "meal", photo: nil))
        for invalid in ["bad name", "a\nb", "https://fixture.invalid", "sk-example", String(repeating: "x", count: 161)] {
            profile.textModel = invalid
            XCTAssertThrowsError(try profile.validated())
        }
    }

    func testBothChecksAndRealRequestsUseTheSameDecoder() async throws {
        let config = isolatedSession()
        let sampleResult = try await MealAPI.test(.text, settings: settings(), key: "fixture", configuration: config) {
            XCTFail("No image for text"); return Data()
        }
        XCTAssertEqual(sampleResult.totalKcal, 116)
        XCTAssertEqual(sampleResult.summaryText, "米饭 · 116 千卡")
        XCTAssertNil(config.urlCache)
        XCTAssertNil(config.httpCookieStorage)
        XCTAssertFalse(config.httpShouldSetCookies)
        XCTAssertNil(config.urlCredentialStorage)
        XCTAssertEqual(config.timeoutIntervalForResource, 30)
        try await MealAPI.test(.photo, settings: settings(), key: "fixture", configuration: isolatedSession()) {
            Data([1])
        }
        let request = try settings().request(text: "一份米饭", photo: nil)
        let result = try await MealAPI.estimate(request, key: "fixture", configuration: isolatedSession())
        XCTAssertEqual(result.foods.first?.kcal, 116)
    }

    func testServerErrorsAreActionableAndNeverEchoResponseBodies() async throws {
        for (scenario, hint) in [("html", "已连通"), ("empty", "已连通"), ("zero", "已连通"),
                                 ("short", "未完整回答"), ("refused", "未完整回答"),
                                 ("oversize", "过大"), ("stream", "过大"), ("denied", "401"),
                                 ("redirected", "原地址"), ("timeout", "超时")] {
            do {
                try await MealAPI.test(.text, settings: settings(scenario), key: "fixture",
                                       configuration: isolatedSession()) { Data() }
                XCTFail("Unexpected success for \(scenario)")
            } catch {
                let message = try XCTUnwrap(error as? InputError).message
                XCTAssertTrue(message.contains(hint), "\(scenario): \(message)")
                XCTAssertFalse(message.contains("do-not-display"))
                XCTAssertFalse(message.contains("fixture"))
            }
        }
        for scenario in ["short", "refused"] {
            let meal = try settings(scenario).request(text: "米饭", photo: nil)
            do {
                _ = try await MealAPI.estimate(meal, key: "fixture", configuration: isolatedSession())
                XCTFail("A partial answer must not become a meal")
            } catch {
                XCTAssertEqual(error as? InputError, MealEstimate.unfinished)
            }
        }
    }

    func testCancelledCheckDoesNotContinue() async {
        let config = isolatedSession()
        let profile = settings()
        let action = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            try await MealAPI.test(.text, settings: profile, key: "fixture", configuration: config) { Data() }
        }
        do {
            try await action.value
            XCTFail("Unexpected success")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
    }

    func testHTTPAndNetworkMessagesPointToTheNextStep() throws {
        try MealAPI.checkStatus(200, photo: false)
        for (code, hint) in [(307, "跳转"), (400, "视觉"), (401, "API Key"), (402, "余额"),
                             (403, "授权"), (404, "地址"), (408, "超时"), (413, "减小"),
                             (422, "视觉"), (429, "额度"), (502, "暂时"), (504, "超时")] {
            XCTAssertThrowsError(try MealAPI.checkStatus(code, photo: true)) { error in
                XCTAssertEqual((error as? InputError)?.message.contains(hint), true)
            }
        }
        XCTAssertTrue(MealAPI.networkError(.dnsLookupFailed).message.contains("域名"))
        XCTAssertTrue(MealAPI.networkError(.serverCertificateUntrusted).message.contains("证书"))
        XCTAssertTrue(MealAPI.networkError(.notConnectedToInternet).message.contains("网络"))

        let jsonError = Data(#"{"error":{"message":"Model not found"}}"#.utf8)
        XCTAssertThrowsError(try MealAPI.checkStatus(404, photo: false, errorData: jsonError)) { error in
            let message = (error as? InputError)?.message ?? ""
            XCTAssertTrue(message.contains("Model not found"))
        }
        let secretError = Data(#"{"error":{"message":"Invalid key sk-secret123"}}"#.utf8)
        XCTAssertThrowsError(try MealAPI.checkStatus(401, photo: false, errorData: secretError, secret: "sk-secret123")) { error in
            let message = (error as? InputError)?.message ?? ""
            XCTAssertFalse(message.contains("sk-secret123"))
        }
    }

    func testRedirectsAreNeverFollowed() throws {
        let session = URLSession(configuration: isolatedSession())
        defer { session.invalidateAndCancel() }
        let url = try settings().validated().url
        let changed = try settings("other").validated().url
        let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 307, httpVersion: nil,
                                                     headerFields: ["Location": changed.absoluteString]))
        let seen = expectation(description: "Redirect refused")
        RefuseMealRedirect().urlSession(session, task: session.dataTask(with: url),
                                       willPerformHTTPRedirection: response, newRequest: URLRequest(url: changed)) {
            XCTAssertNil($0)
            seen.fulfill()
        }
        wait(for: [seen], timeout: 1)
    }
}
