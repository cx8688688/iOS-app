import Foundation

final class RefuseMealRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
    ) { completionHandler(nil) }
}

enum MealAPI {
    private static let sizeLimit = 1_000_000

    @discardableResult
    static func test(
        _ input: MealInput, settings: MealAPISettings, key: String,
        configuration: URLSessionConfiguration = .ephemeral, bowl: () throws -> Data
    ) async throws -> MealEstimate {
        let sample = try settings.sample(input, bowl: bowl)
        return try await send(sample, key: key, testing: true, configuration: configuration)
    }

    static func estimate(_ meal: MealRequest, key: String,
                         configuration: URLSessionConfiguration = .ephemeral) async throws -> MealEstimate {
        try await send(meal, key: key, testing: false, configuration: configuration)
    }

    private static func send(_ meal: MealRequest, key: String, testing: Bool,
                             configuration: URLSessionConfiguration) async throws -> MealEstimate {
        try Task.checkCancellation()
        let token = try MealAPISettings.key(typed: key, endpoint: meal.endpoint) { _ in "" }
        var request = URLRequest(url: meal.endpoint.url, timeoutInterval: testing ? 25 : 60)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.httpBody = try meal.body()
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.timeoutIntervalForResource = testing ? 30 : 75
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        do {
            let (bytes, response) = try await session.bytes(for: request, delegate: RefuseMealRedirect())
            try Task.checkCancellation()
            guard let http = response as? HTTPURLResponse, http.url == meal.endpoint.url else {
                throw InputError("没有收到原地址的有效回复，请检查接口。")
            }
            guard response.expectedContentLength <= sizeLimit else {
                throw InputError("回复过大，请检查模型和接口。")
            }
            var data = Data()
            let readLimit = (200..<300).contains(http.statusCode) ? sizeLimit : 8_192
            for try await byte in bytes {
                if data.count >= readLimit {
                    if (200..<300).contains(http.statusCode) {
                        throw InputError("回复过大，请检查模型和接口。")
                    }
                    break
                }
                data.append(byte)
                if data.count.isMultiple(of: 4096) { try Task.checkCancellation() }
            }
            try Task.checkCancellation()
            try checkStatus(http.statusCode, photo: meal.photo != nil, errorData: data, secret: token)
            do {
                let result = try MealEstimate.parse(data)
                if testing && !result.foods.contains(where: { $0.kcal > 0 }) { throw MealEstimate.invalid }
                return result
            } catch let error as InputError where error == MealEstimate.unfinished {
                throw error
            } catch where testing {
                throw InputError("已连通，但未返回可用的食物数据。请确认模型支持 Chat Completions 和 JSON 输出。")
            }
        } catch let error as URLError {
            if error.code == .cancelled || Task.isCancelled { throw CancellationError() }
            throw networkError(error.code)
        }
    }

    private struct APIErrorEnvelope: Decodable {
        struct Detail: Decodable { let message: String? }
        let error: Detail?
        let message: String?
    }

    static func checkStatus(_ status: Int, photo: Bool, errorData: Data = Data(), secret: String = "") throws {
        let reason: String
        switch status {
        case 200..<300: return
        case 300..<400: reason = "已阻止跳转，请改用最终的 HTTPS 地址。"
        case 400, 415, 422:
            reason = photo ? "请核对视觉模型是否支持图片和图文混合输入。" : "请检查模型 ID 和 Chat Completions 格式。"
        case 401: reason = "认证失败，请核对该地址的 API Key。"
        case 402: reason = "请检查服务商账户的余额或额度。"
        case 403: reason = "没有访问权限，请核对模型授权和服务地区。"
        case 404: reason = "未找到接口或模型，请核对服务地址和模型 ID。"
        case 408, 504: reason = "服务响应超时，请稍后再试。"
        case 413: reason = "服务商不接受这么大的请求，请减小照片或缩短描述。"
        case 429: reason = "请求过于频繁或额度不足，请稍后再试或检查额度。"
        case 500...599: reason = "服务商暂时不可用，请稍后再试。"
        default: reason = "请核对接口和模型配置。"
        }
        if let detail = safeServerDetail(from: errorData, secret: secret) {
            throw InputError("HTTP \(status) · \(reason)（\(detail)）")
        }
        throw InputError("HTTP \(status) · \(reason)")
    }

    private static func safeServerDetail(from data: Data, secret: String) -> String? {
        guard !data.isEmpty, data.count <= 8_192,
              let envelope = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data),
              let raw = (envelope.error?.message ?? envelope.message)?.trimmed,
              !raw.isEmpty else { return nil }
        let singleLine = raw.replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: " ")
        guard !singleLine.contains("<"), !singleLine.contains(">"),
              !singleLine.lowercased().contains("sk-"), !singleLine.lowercased().contains("bearer "),
              (secret.isEmpty || !singleLine.contains(secret)) else { return nil }
        if singleLine.count > 100 { return String(singleLine.prefix(100)) + "…" }
        return singleLine
    }

    static func networkError(_ code: URLError.Code) -> InputError {
        switch code {
        case .timedOut: return InputError("请求超时，请检查网络，或换用响应更快的模型。")
        case .notConnectedToInternet, .dataNotAllowed:
            return InputError("网络不可用，请检查无线局域网或蜂窝网络权限。")
        case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
            return InputError("连接不到服务，请核对域名、端口和当前网络。")
        case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate,
             .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid:
            return InputError("无法验证服务的安全连接，请核对 HTTPS 地址和证书。")
        default: return InputError("网络连接中断，请检查网络后重试。")
        }
    }
}
