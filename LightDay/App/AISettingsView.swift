import SwiftUI

func mealErrorMessage(_ error: Error) -> String {
    if let failure = error as? InputError { return failure.message }
    if let failure = error as? KeychainService.AccessError { return failure.localizedDescription }
    return "本次处理未完成，输入已保留。请稍后重试或改用手动记录。"
}

struct AISettingsView: View {
    private enum Trial: Hashable {
        case device(MealInput)
        case api(MealInput)

        var identifier: String {
            switch self {
            case .device(.text): return "device"
            case .device(.photo): return "devicePhoto"
            case .api(.text): return "text"
            case .api(.photo): return "photo"
            }
        }
    }

    private struct Feedback {
        let message: String
        let detail: String?
        let icon: String
        let passed: Bool
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @AppStorage("lightday.ai.url") private var url = ""
    @AppStorage("lightday.ai.text") private var textModel = ""
    @AppStorage("lightday.ai.vision") private var visionModel = ""
    @State private var draft = MealAPISettings()
    @State private var secret = ""
    @State private var hasKey = false
    @State private var loaded = false
    @State private var confirmRemove = false
    @State private var preset: MealAPISettings?
    @State private var support = AppleMealService.check()
    @State private var active: Trial?
    @State private var task: Task<Void, Never>?
    @State private var results: [Trial: Feedback] = [:]
    @State private var problem: String?
    @State private var feedbackSuccess = 0
    @State private var feedbackError = 0
    @State private var feedbackSelect = 0
    @FocusState private var field: String?

    private var hasCredentials: Bool {
        if secret.isEmpty { return hasKey }
        guard let endpoint = draft.endpoint else { return false }
        return (try? MealAPISettings.key(typed: secret, endpoint: endpoint) { _ in "" }) != nil
    }
    private var canSave: Bool {
        active == nil && hasCredentials && (try? draft.validated()) != nil
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                Form {
                    deviceSection
                    configuration
                    testSection
                    if hasKey {
                        Section {
                            Button("删除此地址的密钥", role: .destructive) { confirmRemove = true }
                                .disabled(active != nil)
                        } footer: {
                            Text("仅删除上方服务地址的密钥。其他地址的密钥不会变。")
                        }
                    }
                }
                .scrollDismissesKeyboard(.interactively)
                .navigationTitle("识别设置").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    SheetHeader(title: "取消")
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") { save() }.disabled(!canSave).accessibilityIdentifier("api.save")
                    }
                    ToolbarItemGroup(placement: .keyboard) {
                        if draft.endpoint != nil {
                            Button("前往快速测试") {
                                field = nil
                                withAnimation { proxy.scrollTo("apiDestination", anchor: .top) }
                            }
                            .accessibilityIdentifier("api.keyboard.tests")
                        }
                        Spacer()
                        Button("完成") { field = nil }.accessibilityIdentifier("api.keyboard.done")
                    }
                }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                draft = MealAPISettings(address: url, textModel: textModel, visionModel: visionModel)
                refreshKey()
            }
            .onChange(of: phase) { _, next in
                if next == .active { refreshSupport(); refreshKey() }
            }
            .onChange(of: draft) { old, new in
                if old.address != new.address {
                    secret = ""
                    refreshKey()
                }
                clearAPIResults()
            }
            .onChange(of: secret) { _, _ in clearAPIResults() }
            .onDisappear { task?.cancel() }
            .interactiveDismissDisabled(active != nil)
            .alert("切换服务示例？", isPresented: Binding(get: { preset != nil }, set: { if !$0 { preset = nil } })) {
                if let preset {
                    Button("填入示例") { use(preset) }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("将替换当前填写的地址和模型，清空未保存的密钥。已保存的配置仍会保留到你点保存。")
            }
            .alert("删除这个地址的密钥？", isPresented: $confirmRemove) {
                Button("删除", role: .destructive) { removeKey() }
                Button("取消", role: .cancel) {}
            } message: {
                Text(verbatim: draft.endpoint?.url.absoluteString ?? "")
            }
            .savingError($problem)
            .sensoryFeedback(.success, trigger: feedbackSuccess)
            .sensoryFeedback(.error, trigger: feedbackError)
            .sensoryFeedback(.selection, trigger: feedbackSelect)
        }
    }

    private var deviceSection: some View {
        Section {
            Label(support.textAvailable ? "Apple 智能可用" : "Apple 智能暂不可用",
                  systemImage: support.textAvailable ? "checkmark.circle.fill" : "iphone")
                .font(.headline).accessibilityIdentifier("api.device.status")
            Text(support.detail).font(.subheadline).foregroundStyle(.secondary)
            if support.textAvailable {
                trialButton(.device(.text), title: "测试本机文字", icon: "sparkles", enabled: true)
                if support.supports(photo: true) {
                    trialButton(.device(.photo), title: "测试本机图片", icon: "photo", enabled: true)
                }
            } else {
                Button("重新检查本机模型") { refreshSupport() }.disabled(active != nil)
            }
        } header: { Text("本机识别") }
        footer: {
            Text(support.textAvailable ? "用「熟米饭 100 克」或内置餐碗图在本机测试。不会发送到第三方或记入日记。" :
                    "可直接用食物表换算克数，或按需配置下方的 API。不会自动发送到云端。")
        }
    }

    private var configuration: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("快捷填入服务示例").font(.footnote).foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Button { choose(.qwen) } label: {
                        Text("千问 · 北京").frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .accessibilityIdentifier("api.example.qwen")
                    Button { choose(.deepSeek) } label: {
                        Text("DeepSeek").frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .accessibilityIdentifier("api.example.deepseek")
                    Button { choose(.siliconFlow) } label: {
                        Text("硅基流动").frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .accessibilityIdentifier("api.example.siliconflow")
                }
                .buttonStyle(.bordered).font(.footnote.weight(.semibold))
            }
            TextField("服务地址，如 https://…/v1", text: $draft.address)
                .keyboardType(.URL).focused($field, equals: "address")
                .accessibilityLabel("服务地址").accessibilityIdentifier("api.address")
            TextField("文本模型 ID", text: $draft.textModel)
                .focused($field, equals: "text").accessibilityIdentifier("api.model.text")
            TextField("视觉模型 ID", text: $draft.visionModel)
                .focused($field, equals: "photo").accessibilityIdentifier("api.model.photo")
            SecureField(hasKey ? "已存密钥，留空保留" : "API Key", text: $secret)
                .focused($field, equals: "key")
                .accessibilityLabel("API Key").accessibilityIdentifier("api.key")
                .disabled(draft.endpoint == nil)
            if hasKey {
                Label(secret.isEmpty ? "使用此地址已存的密钥" : "本次测试使用新填的密钥",
                      systemImage: "key.fill").font(.footnote)
            }
        } header: { Text("自己的 API · 可选") }
        footer: {
            Text("支持千问、DeepSeek、硅基流动及任意兼容 Chat Completions 的 HTTPS 地址。至少填一个模型，照片需视觉模型（如硅基流动的 Qwen2.5-VL）。密钥按地址保存在本机钥匙串。")
        }
        .autocorrectionDisabled().textInputAutocapitalization(.never)
        .disabled(active != nil)
    }

    private var testSection: some View {
        Section {
            if let endpoint = draft.endpoint {
                Text(verbatim: endpoint.url.absoluteString)
                    .font(.footnote).textSelection(.enabled).accessibilityIdentifier("api.destination").id("apiDestination")
            }
            if let hint = inputHint {
                Label(hint, systemImage: "info.circle").font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("api.hint")
            }
            Text("每次测试只向上方地址发送一个固定样例和估算指令，可能产生少量费用。不发送你的照片或日记，也不会自动保存。")
                .font(.footnote).foregroundStyle(.secondary)
            ForEach(MealInput.allCases, id: \.self) { input in
                let model = draft.model(for: input)
                let photo = input == .photo
                trialButton(.api(input), title: "测试" + input.rawValue, icon: photo ? "photo" : "text.alignleft",
                            enabled: draft.endpoint != nil && !model.isEmpty &&
                                (try? MealAPISettings.checkModel(model)) != nil && hasCredentials)
                if !model.isEmpty, (try? MealAPISettings.checkModel(model)) != nil {
                    HStack {
                        if photo {
                            Image("Bowl").resizable().scaledToFit().frame(width: 36, height: 36)
                                .accessibilityHidden(true)
                        }
                        Text(verbatim: (photo ? "内置餐碗示例图" : "熟米饭 100 克") + " · " + model)
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        } header: { Text("快速测试 API") }
        footer: { Text("通过表示接口返回了可解析的食物数据，估算仍需核对。点右上角「保存」后用于记餐。") }
    }

    private var inputHint: String? {
        if draft.address.trimmed.isEmpty { return "先选择服务示例，或填写自己的地址。" }
        do {
            let endpoint = try draft.validated()
            if secret.isEmpty && !hasKey { return "请填写此地址的 API Key。" }
            if !secret.isEmpty {
                _ = try MealAPISettings.key(typed: secret, endpoint: endpoint) { _ in "" }
            }
            return nil
        } catch { return mealErrorMessage(error) }
    }

    @ViewBuilder
    private func trialButton(_ trial: Trial, title: String, icon: String, enabled: Bool) -> some View {
        if active == trial {
            HStack {
                ProgressView()
                Text("测试中…")
                Spacer()
                Button("取消测试") { cancel() }.accessibilityIdentifier("api.cancel")
            }
        } else {
            Button { run(trial) } label: {
                Label(title, systemImage: icon).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .disabled(!enabled || active != nil)
            .accessibilityIdentifier("api.test." + trial.identifier)
        }
        if let result = results[trial] {
            VStack(alignment: .leading, spacing: 4) {
                Label(result.message, systemImage: result.icon)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(result.passed ? Palette.mint : .orange)
                    .accessibilityIdentifier("api.result." + trial.identifier)
                if let detail = result.detail, !detail.isEmpty {
                    Text(verbatim: "识别预览：" + detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 26)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func choose(_ value: MealAPISettings) {
        if draft == MealAPISettings() && secret.isEmpty { use(value) }
        else { preset = value }
    }

    private func use(_ value: MealAPISettings) {
        feedbackSelect += 1
        secret = ""
        draft = value
        field = "key"
    }

    private func refreshKey() {
        hasKey = false
        guard let endpoint = draft.endpoint, !LightDayApp.isUITest else { return }
        do { hasKey = try KeychainService.contains(endpoint.account) }
        catch { problem = mealErrorMessage(error) }
    }

    private func refreshSupport() {
        let current = AppleMealService.check()
        if current != support {
            results[.device(.text)] = nil
            results[.device(.photo)] = nil
        }
        support = current
    }

    private func clearAPIResults() {
        results[.api(.text)] = nil
        results[.api(.photo)] = nil
    }

    private func run(_ trial: Trial) {
        guard active == nil else { return }
        field = nil
        active = trial
        results[trial] = nil
        task = Task { @MainActor in
            let start = ContinuousClock.now
            do {
                try Task.checkCancellation()
                let estimate: MealEstimate
                switch trial {
                case .device(let input):
                    let sample = try input.sample(bowl: AIImagePreparation.sampleBowl)
                    let result = try await AppleMealService.estimate(text: sample.text, photo: sample.photo)
                    guard result.foods.contains(where: { $0.kcal > 0 }) else { throw MealEstimate.invalid }
                    estimate = result
                case .api(let input):
                    let endpoint = try AIEndpoint(draft.address)
                    let key = try MealAPISettings.key(typed: secret, endpoint: endpoint, saved: KeychainService.read)
                    estimate = try await MealAPI.test(input, settings: draft, key: key, bowl: AIImagePreparation.sampleBowl)
                }
                try Task.checkCancellation()
                let elapsed = start.duration(to: .now).components
                let seconds = Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
                results[trial] = Feedback(
                    message: "测试通过 · \(seconds.oneDecimal) 秒",
                    detail: estimate.summaryText,
                    icon: "checkmark.circle.fill",
                    passed: true
                )
                feedbackSuccess += 1
            } catch {
                guard !Task.isCancelled else { return }
                results[trial] = Feedback(
                    message: mealErrorMessage(error),
                    detail: nil,
                    icon: "exclamationmark.triangle.fill",
                    passed: false
                )
                feedbackError += 1
            }
            active = nil
            task = nil
        }
    }

    private func cancel() {
        task?.cancel()
        task = nil
        if let active { results[active] = Feedback(message: "已取消测试", detail: nil, icon: "xmark.circle", passed: false) }
        active = nil
    }

    private func removeKey() {
        guard let endpoint = draft.endpoint else { return }
        do {
            try KeychainService.save("", for: endpoint.account)
            secret = ""
            clearAPIResults()
            refreshKey()
        } catch { problem = mealErrorMessage(error) }
    }

    private func save() {
        guard active == nil else { return }
        do {
            let endpoint = try draft.validated()
            let key = try MealAPISettings.key(typed: secret, endpoint: endpoint, saved: KeychainService.read)
            if !secret.isEmpty { try KeychainService.save(key, for: endpoint.account) }
            url = draft.address.trimmed
            textModel = draft.textModel.trimmed
            visionModel = draft.visionModel.trimmed
            secret = ""
            feedbackSuccess += 1
            dismiss()
        } catch { problem = mealErrorMessage(error) }
    }
}
