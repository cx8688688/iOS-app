import Foundation

enum AIProbe: String {
    case text, vision

    var prompt: String {
        self == .text ? "请只回复 OK" : "请用一个词回答图片的主要颜色。"
    }

    func matches(_ response: String) -> Bool {
        let result = response.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).lowercased()
        return self == .text ? result == "ok" : ["蓝", "蓝色", "blue", "纯蓝色", "深蓝色"].contains(result)
    }
}

enum AIEngineMode: String, CaseIterable, Identifiable {
    case cloudAPI
    case localOnDevice

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .cloudAPI: return "云端 API"
        case .localOnDevice: return "Apple 智能 · 本机"
        }
    }
}

enum AIProviderPreset: String, CaseIterable, Identifiable {
    case siliconflow
    case qwen
    case doubao
    case deepseek
    case openai
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .siliconflow: return "硅基流动"
        case .qwen: return "通义千问（百炼）"
        case .doubao: return "豆包（火山方舟）"
        case .deepseek: return "DeepSeek"
        case .openai: return "OpenAI / ChatGPT"
        case .custom: return "自定义 OpenAI 兼容接口"
        }
    }

    var defaultBaseURL: String {
        switch self {
        case .siliconflow: return "https://api.siliconflow.cn/v1"
        case .qwen: return "https://dashscope.aliyuncs.com/compatible-mode/v1"
        case .doubao: return "https://ark.cn-beijing.volces.com/api/v3"
        case .deepseek: return "https://api.deepseek.com/v1"
        case .openai: return "https://api.openai.com/v1"
        case .custom: return ""
        }
    }

    var suggestedTextModel: String {
        switch self {
        case .siliconflow: return "Qwen/Qwen3-8B"
        case .qwen: return "qwen-plus"
        case .doubao: return ""
        case .deepseek: return "deepseek-flash"
        case .openai: return "gpt-4o-mini"
        case .custom: return ""
        }
    }

    var suggestedVisionModel: String {
        switch self {
        case .siliconflow: return "Qwen/Qwen3-VL-8B-Instruct"
        case .qwen: return "qwen3-vl-plus"
        case .doubao: return ""
        case .deepseek: return "deepseek-flash"
        case .openai: return "gpt-4o-mini"
        case .custom: return ""
        }
    }
}

enum AIError: LocalizedError, Equatable {
    case missingAPIKey
    case missingBaseURL
    case invalidBaseURL
    case requestTimedOut
    case missingTextModel
    case missingVisionModel
    case localModelUnavailable
    case localImageUnsupported
    case localGeneration(String)
    case emptyInput
    case httpError(statusCode: Int, message: String)
    case invalidResponse(String)
    case networkError(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "尚未配置 API Key，请先在 AI 设置中填写。"
        case .missingBaseURL:
            return "API 地址（Base URL）不能为空。"
        case .invalidBaseURL:
            return "请填写 HTTPS 接口地址，地址中不能包含用户名、密码、查询参数或片段。"
        case .requestTimedOut:
            return "服务商响应超时，输入已保留。请确认网络或稍后重试。"
        case .missingTextModel:
            return "尚未配置文本模型 ID。"
        case .missingVisionModel:
            return "请在 AI 设置中填写支持图片的视觉模型 ID，或改用文字。"
        case .localModelUnavailable:
            return DeviceAIStatus.requiresUpdate.message
        case .localImageUnsupported:
            return "当前本机模型无法处理图片。请检查 iOS 27 或更新系统和本机模型支持，也可移除图片或仅本次选择云端。"
        case let .localGeneration(reason):
            return reason
        case .emptyInput:
            return "请先输入文字或选择照片。"
        case let .httpError(code, msg):
            if code == 401 { return "API Key 无效或已过期（HTTP 401）。" }
            if code == 402 { return "服务商提示余额不足，请检查账户与额度（HTTP 402）。" }
            if code == 403 { return "没有调用权限，请检查模型开通状态和密钥的适用范围（HTTP 403）。" }
            if code == 404 { return "未找到接口或模型，请检查地址和模型 ID（HTTP 404）。" }
            if code == 429 { return "请求过于频繁或额度不足（HTTP 429）。" }
            return "接口请求失败（HTTP \(code)）：\(msg)"
        case let .invalidResponse(reason):
            return "AI 返回格式校验失败：\(reason)"
        case let .networkError(reason):
            return "网络请求异常：\(reason)"
        }
    }
}

struct WorkoutDraftSet: Identifiable, Equatable {
    var id = UUID()
    var type: SetType
    var weightKg: Double?
    var reps: Int?
}

struct WorkoutDraft: Equatable {
    var title: String
    var exercises: [TemplateDraftExercise]
    var notes: String
    var uncertainties: [String]
    var rawInput: String
}

struct MealDraftItem: Identifiable, Equatable {
    var id = UUID()
    var name: String
    var portion: String
    var kcal: Double
    var proteinG: Double?
    var carbsG: Double?
    var fatG: Double?
}

struct MealDraft: Equatable, Identifiable {
    var id = UUID()
    var mealType: MealType
    var items: [MealDraftItem]
    var notes: String
    var uncertainties: [String]
    var rawInput: String

    var totalKcal: Double {
        items.reduce(0) { $0 + max(0, $1.kcal) }
    }
}

struct TemplateDraftExercise: Identifiable, Equatable {
    var id = UUID()
    var name: String
    var defaultRestSeconds: Int
    var notes: String
    var sets: [WorkoutDraftSet]
}

struct TemplateDraft: Equatable {
    var name: String
    var notes: String
    var exercises: [TemplateDraftExercise]
    var uncertainties: [String]
    var rawInput: String
}

struct WeeklyPlanDayDraft: Identifiable, Equatable {
    var id = UUID()
    var weekday: Weekday
    var isRestDay: Bool
    var label: String
    var templateDraft: TemplateDraft?
}

struct WeeklyPlanDraft: Equatable {
    var name: String
    var goalSummary: String
    var days: [WeeklyPlanDayDraft]
    var rawInput: String = ""
    var uncertainties: [String]
    var dietAdvice: String?

    mutating func swapSchedule(_ first: Weekday, with second: Weekday) {
        guard first != second, let a = days.firstIndex(where: { $0.weekday == first }),
              let b = days.firstIndex(where: { $0.weekday == second }) else { return }
        days.swapAt(a, b)
        for (index, weekday) in [(a, first), (b, second)] {
            let original = days[index].weekday
            if days[index].label == "\(original.fullLabel)训练" {
                days[index].label = "\(weekday.fullLabel)训练"
            }
            days[index].weekday = weekday
        }
    }
}

struct WeeklyPlanInput: Equatable {
    var daysPerWeek: Int
    var scene: TemplateScene
    var goal: DietGoalMode
    var extraNotes: String

    var userText: String {
        var lines = [
            "每周训练天数：\(daysPerWeek) 天",
            "训练场景：\(scene.displayName)",
            "目标：\(goal.displayName)"
        ]
        let notes = extraNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !notes.isEmpty { lines.append("补充要求：\(notes)") }
        return lines.joined(separator: "\n")
    }
}

protocol AIProvider {
    func parseWorkout(text: String) async throws -> WorkoutDraft
    func generateTemplate(prompt: String) async throws -> TemplateDraft
    func importTemplateFromImage(text: String?, imageJPEGData: Data) async throws -> TemplateDraft
    func generateWeeklyPlan(_ input: WeeklyPlanInput) async throws -> WeeklyPlanDraft
    func estimateMeal(text: String?, imageJPEGData: Data?) async throws -> MealDraft
    func generatePersonalAdvice(text: String) async throws -> String
}

struct AIEndpoint: Equatable {
    let url: URL

    var keychainAccount: String { "chat.v2." + url.absoluteString }

    init(_ baseURL: String) throws {
        let raw = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { throw AIError.missingBaseURL }
        guard var parts = URLComponents(string: raw),
              parts.scheme?.lowercased() == "https",
              let host = parts.host, !host.isEmpty,
              parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil,
              !raw.contains("\\"), !raw.contains(where: \.isWhitespace),
              !parts.path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." }) else {
            throw AIError.invalidBaseURL
        }
        parts.scheme = "https"
        parts.host = host.lowercased()
        if parts.port == 443 { parts.port = nil }
        while parts.percentEncodedPath.hasSuffix("/") { parts.percentEncodedPath.removeLast() }
        if !parts.percentEncodedPath.hasSuffix("/chat/completions") {
            parts.percentEncodedPath += "/chat/completions"
        }
        guard let url = parts.url else { throw AIError.invalidBaseURL }
        self.url = url
    }
}

struct AISettings: Equatable {
    var engineMode: AIEngineMode = .cloudAPI
    var preset: AIProviderPreset = .siliconflow
    var baseURL = AIProviderPreset.siliconflow.defaultBaseURL
    var textModel = AIProviderPreset.siliconflow.suggestedTextModel
    var visionModel = AIProviderPreset.siliconflow.suggestedVisionModel

    var endpoint: AIEndpoint? { try? AIEndpoint(baseURL) }

    mutating func applyPreset(_ next: AIProviderPreset) {
        guard next != preset else { return }
        preset = next
        baseURL = next.defaultBaseURL
        textModel = next.suggestedTextModel
        visionModel = next.suggestedVisionModel
    }
}

final class AIConfigurationStore: ObservableObject {
    private enum Keys {
        static let engineMode = "trainlog.ai.engineMode"
        static let preset = "trainlog.ai.preset"
        static let baseURL = "trainlog.ai.baseURL"
        static let textModel = "trainlog.ai.textModel"
        static let visionModel = "trainlog.ai.visionModel"
        static let legacyAccount = "active_openai_compatible_api_key"
    }

    @Published private(set) var settings: AISettings
    @Published private(set) var hasKey = false
    @Published private(set) var keyAccessError: String?
    @Published private(set) var hasLegacyKey = false

    init() {
        let defaults = UserDefaults.standard
        let preset = defaults.string(forKey: Keys.preset).flatMap(AIProviderPreset.init(rawValue:)) ?? .siliconflow
        settings = AISettings(
            engineMode: defaults.string(forKey: Keys.engineMode).flatMap(AIEngineMode.init(rawValue:)) ?? .cloudAPI,
            preset: preset,
            baseURL: defaults.string(forKey: Keys.baseURL) ?? preset.defaultBaseURL,
            textModel: defaults.string(forKey: Keys.textModel) ?? preset.suggestedTextModel,
            visionModel: defaults.string(forKey: Keys.visionModel) ?? preset.suggestedVisionModel
        )
        refreshKeyStatus()
    }

    func refreshKeyStatus() {
        do {
            hasKey = try hasSavedKey(for: settings)
            hasLegacyKey = try !KeychainService.read(for: Keys.legacyAccount).isEmpty
            keyAccessError = nil
        } catch {
            keyAccessError = error.localizedDescription
        }
    }

    func hasSavedKey(for draft: AISettings) throws -> Bool {
        guard let endpoint = draft.endpoint else { return false }
        return try !KeychainService.read(for: endpoint.keychainAccount).isEmpty
    }

    func deleteLegacyKey() throws {
        try KeychainService.save("", for: Keys.legacyAccount)
        hasLegacyKey = false
    }

    func save(_ draft: AISettings, newKey: String?, deleteKey: Bool) throws {
        var next = draft
        if next.engineMode == .localOnDevice {
            next = settings
            next.engineMode = .localOnDevice
        } else {
            next.baseURL = next.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            next.textModel = next.textModel.trimmingCharacters(in: .whitespacesAndNewlines)
            next.visionModel = next.visionModel.trimmingCharacters(in: .whitespacesAndNewlines)
            let endpoint = try AIEndpoint(next.baseURL)
            if deleteKey {
                try KeychainService.save("", for: endpoint.keychainAccount)
            } else if let newKey {
                let value = newKey.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !value.isEmpty, !value.contains(where: \.isWhitespace) else { throw AIError.missingAPIKey }
                try KeychainService.save(value, for: endpoint.keychainAccount)
            }
        }
        let defaults = UserDefaults.standard
        defaults.set(next.engineMode.rawValue, forKey: Keys.engineMode)
        defaults.set(next.preset.rawValue, forKey: Keys.preset)
        defaults.set(next.baseURL, forKey: Keys.baseURL)
        defaults.set(next.textModel, forKey: Keys.textModel)
        defaults.set(next.visionModel, forKey: Keys.visionModel)
        settings = next
        refreshKeyStatus()
    }

    var isCloudConfigured: Bool {
        settings.engineMode == .cloudAPI && hasKey && settings.endpoint != nil &&
        (!settings.textModel.isEmpty || !settings.visionModel.isEmpty)
    }

    func makeProvider(cloudForThisRequest: Bool = false) throws -> AIProvider {
        if settings.engineMode == .localOnDevice && !cloudForThisRequest { return LocalAIProvider() }
        return try Self.cloudProvider(for: settings)
    }

    static func cloudProvider(
        for draft: AISettings, enteredKey: String = "", deletingKey: Bool = false,
        readKey: (String) throws -> String = KeychainService.read(for:)
    ) throws -> OpenAICompatibleProvider {
        let endpoint = try AIEndpoint(draft.baseURL)
        guard !deletingKey else { throw AIError.missingAPIKey }
        let key = enteredKey.isEmpty ? try readKey(endpoint.keychainAccount) : enteredKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, !key.contains(where: \.isWhitespace) else { throw AIError.missingAPIKey }
        return OpenAICompatibleProvider(
            baseURL: endpoint.url.absoluteString, apiKey: key, textModel: draft.textModel, visionModel: draft.visionModel
        )
    }
}
