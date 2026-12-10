import Foundation

enum AIEngineMode: String, CaseIterable, Identifiable {
    case cloudAPI
    case localOnDevice

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .cloudAPI: return "云端 API（推荐）"
        case .localOnDevice: return "手机端侧模型（预留接口）"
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
        case .siliconflow: return "Qwen/Qwen2.5-7B-Instruct"
        case .qwen: return "qwen-plus"
        case .doubao: return ""
        case .deepseek: return "deepseek-chat"
        case .openai: return "gpt-4o-mini"
        case .custom: return ""
        }
    }

    var suggestedVisionModel: String {
        switch self {
        case .siliconflow: return "Qwen/Qwen2.5-VL-72B-Instruct"
        case .qwen: return "qwen-vl-max"
        case .doubao: return ""
        case .deepseek: return ""
        case .openai: return "gpt-4o-mini"
        case .custom: return ""
        }
    }
}

enum AIError: LocalizedError, Equatable {
    case missingAPIKey
    case missingBaseURL
    case missingTextModel
    case missingVisionModel
    case localModelUnavailable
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
        case .missingTextModel:
            return "尚未配置文本模型 ID。"
        case .missingVisionModel:
            return "尚未配置视觉模型 ID，暂无法识图估热量；可在 AI 设置中填写视觉模型或改用文字描述。"
        case .localModelUnavailable:
            return "当前设备暂未开放国行端侧本地模型，请切换为云端 API 模式。"
        case .emptyInput:
            return "请先输入文字或选择照片。"
        case let .httpError(code, msg):
            if code == 401 { return "API Key 无效或已过期（HTTP 401）。" }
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

struct WorkoutDraftExercise: Identifiable, Equatable {
    var id = UUID()
    var name: String
    var notes: String
    var sets: [WorkoutDraftSet]
}

struct WorkoutDraft: Equatable {
    var title: String
    var exercises: [WorkoutDraftExercise]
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

struct MealDraft: Equatable {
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
    var uncertainties: [String]
}

protocol AIProvider {
    func parseWorkout(text: String, referenceDate: Date) async throws -> WorkoutDraft
    func generateTemplate(prompt: String) async throws -> TemplateDraft
    func importTemplateFromImage(text: String?, imageJPEGData: Data) async throws -> TemplateDraft
    func generateWeeklyPlan(
        profile: BodyProfile,
        health: HealthSnapshot,
        daysPerWeek: Int,
        scene: TemplateScene,
        extraNotes: String
    ) async throws -> WeeklyPlanDraft
    func estimateMeal(text: String?, imageJPEGData: Data?) async throws -> MealDraft
    func generatePersonalAdvice(context: String) async throws -> String
}

final class AIConfigurationStore: ObservableObject {
    private enum Keys {
        static let engineMode = "trainlog.ai.engineMode"
        static let preset = "trainlog.ai.preset"
        static let baseURL = "trainlog.ai.baseURL"
        static let textModel = "trainlog.ai.textModel"
        static let visionModel = "trainlog.ai.visionModel"
        static let keychainAccount = "active_openai_compatible_api_key"
    }

    @Published var engineMode: AIEngineMode {
        didSet { UserDefaults.standard.set(engineMode.rawValue, forKey: Keys.engineMode) }
    }

    @Published var preset: AIProviderPreset {
        didSet { UserDefaults.standard.set(preset.rawValue, forKey: Keys.preset) }
    }

    @Published var baseURL: String {
        didSet { UserDefaults.standard.set(baseURL, forKey: Keys.baseURL) }
    }

    @Published var textModel: String {
        didSet { UserDefaults.standard.set(textModel, forKey: Keys.textModel) }
    }

    @Published var visionModel: String {
        didSet { UserDefaults.standard.set(visionModel, forKey: Keys.visionModel) }
    }

    @Published var apiKey: String {
        didSet { KeychainService.save(apiKey, for: Keys.keychainAccount) }
    }

    init() {
        let savedEngine = UserDefaults.standard.string(forKey: Keys.engineMode)
            .flatMap(AIEngineMode.init(rawValue:)) ?? .cloudAPI
        let savedPreset = UserDefaults.standard.string(forKey: Keys.preset)
            .flatMap(AIProviderPreset.init(rawValue:)) ?? .siliconflow
        let savedURL = UserDefaults.standard.string(forKey: Keys.baseURL) ?? savedPreset.defaultBaseURL
        let savedTextModel = UserDefaults.standard.string(forKey: Keys.textModel) ?? savedPreset.suggestedTextModel
        let savedVisionModel = UserDefaults.standard.string(forKey: Keys.visionModel) ?? savedPreset.suggestedVisionModel

        self.engineMode = savedEngine
        self.preset = savedPreset
        self.baseURL = savedURL
        self.textModel = savedTextModel
        self.visionModel = savedVisionModel.isEmpty ? savedPreset.suggestedVisionModel : savedVisionModel
        self.apiKey = KeychainService.read(for: Keys.keychainAccount)
    }

    func applyPreset(_ newPreset: AIProviderPreset) {
        preset = newPreset
        if !newPreset.defaultBaseURL.isEmpty {
            baseURL = newPreset.defaultBaseURL
        }
        if !newPreset.suggestedTextModel.isEmpty {
            textModel = newPreset.suggestedTextModel
        }
        if !newPreset.suggestedVisionModel.isEmpty {
            visionModel = newPreset.suggestedVisionModel
        }
    }

    var isCloudConfigured: Bool {
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !textModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func makeProvider() -> AIProvider {
        switch engineMode {
        case .cloudAPI:
            return OpenAICompatibleProvider(
                baseURL: baseURL,
                apiKey: apiKey,
                textModel: textModel,
                visionModel: visionModel
            )
        case .localOnDevice:
            return LocalAIProvider()
        }
    }
}
