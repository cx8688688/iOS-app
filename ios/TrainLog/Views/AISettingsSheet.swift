import SwiftUI

struct AISettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @EnvironmentObject private var aiConfig: AIConfigurationStore
    @State private var draft = AISettings()
    @State private var newKey = ""
    @State private var hasSavedKey = false
    @State private var deleteKey = false
    @State private var confirmDelete = false
    @State private var confirmDeleteLegacy = false
    @State private var errorMessage: String?
    @State private var keyNotice: String?
    @State private var device: DeviceAIStatus.Capabilities?
    @State private var refresh = 0
    @State private var checking: AIProbe?
    @State private var probeTask: Task<Void, Never>?
    @State private var feedback: [AIProbe: ProbeFeedback] = [:]
    @FocusState private var focus: Field?

    private enum Field: String, CaseIterable {
        case address = "接口地址"
        case key = "API Key"
        case textModel = "文本模型"
        case visionModel = "视觉模型"
    }

    private struct ProbeFeedback {
        let text: String
        let success: Bool
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("AI 引擎", selection: $draft.engineMode) {
                        ForEach(AIEngineMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                if draft.engineMode == .localOnDevice {
                    Section {
                        if let device {
                            Label(
                                device.status.message,
                                systemImage: device.status == .ready ? "cpu" : "info.circle"
                            )
                            .foregroundStyle(.secondary)
                            if device.status == .ready {
                                Label(
                                    device.images ? "系统报告支持图片输入，可单独测试识图。" : "当前仅支持本机文字，图片需 iOS 27 及可用视觉模型",
                                    systemImage: device.images ? "photo" : "photo.badge.exclamationmark"
                                )
                                .font(.subheadline)
                            }
                        } else {
                            ProgressView("正在检查本机模型…")
                        }
                        Button("重新检查本机状态") {
                            resetTest()
                            refresh += 1
                        }
                        .accessibilityIdentifier("ai.recheck")
                        .disabled(checking != nil || device == nil)
                    } header: {
                        Text("Apple 智能")
                    } footer: {
                        Text("文字随手记、模板、周计划、餐食和提问无需密钥。本机图片识别取决于系统模型。中国大陆需兼容 Apple 智能的设备及 iOS 27.3 或更新版本，实际可用性以设备检测为准。")
                    }
                    tests
                } else {
                    Section("服务商") {
                        Picker("预设", selection: Binding(
                            get: { draft.preset },
                            set: { draft.applyPreset($0) }
                        )) {
                            ForEach(AIProviderPreset.allCases) { preset in
                                Text(preset.displayName).tag(preset)
                            }
                        }
                        TextField("HTTPS 接口地址", text: $draft.baseURL)
                            .focused($focus, equals: .address)
                            .keyboardType(.URL)
                            .accessibilityLabel("API 地址")
                        if let endpoint = draft.endpoint {
                            Text("实际请求地址\n\(endpoint.url.absoluteString)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        } else {
                            Text("请填写 HTTPS 地址，不含密钥、查询参数或片段。")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.failureRed)
                        }
                    }

                    Section {
                        SecureField(hasSavedKey ? "已有密钥，留空保持不变" : "填写 API Key", text: $newKey)
                            .focused($focus, equals: .key)
                            .accessibilityLabel("API Key")
                            .accessibilityIdentifier("ai.key")
                            .onChange(of: newKey) { _, key in
                                if !key.isEmpty { deleteKey = false }
                            }
                        if hasSavedKey {
                            if deleteKey {
                                Button("保存时将删除此地址的密钥，点此撤销") { deleteKey = false }
                            } else {
                                Button("移除此地址的密钥", role: .destructive) { confirmDelete = true }
                            }
                        }
                        if aiConfig.hasLegacyKey {
                            Text("检测到旧版未绑定地址的密钥。为避免误发，请为当前地址重新填写。旧密钥未自动启用。")
                                .font(.footnote)
                            Button("删除旧版未绑定密钥", role: .destructive) { confirmDeleteLegacy = true }
                        }
                    } header: {
                        Text("系统钥匙串")
                    } footer: {
                        Text("每个接口单独保存密钥。更换地址将清空尚未保存的密钥。")
                        if let keyNotice {
                            Text(keyNotice).foregroundStyle(AppTheme.failureRed)
                                .accessibilityIdentifier("ai.key.notice")
                        }
                    }

                    Section {
                        TextField("文本模型 ID", text: $draft.textModel)
                            .focused($focus, equals: .textModel)
                        TextField("视觉模型 ID（可选）", text: $draft.visionModel)
                            .focused($focus, equals: .visionModel)
                        if !draft.preset.suggestedTextModel.isEmpty &&
                            (draft.textModel != draft.preset.suggestedTextModel || draft.visionModel != draft.preset.suggestedVisionModel) {
                            Button("填入当前预设模型") {
                                draft.textModel = draft.preset.suggestedTextModel
                                draft.visionModel = draft.preset.suggestedVisionModel
                            }
                        }
                    } header: {
                        Text("模型")
                    } footer: {
                        Text("请按服务商实际开放的模型填写。图片需使用视觉模型。苹果健康数据只在本机分析。")
                    }
                    tests
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let field = focus, !isLocal {
                    InputNavigationBar(fields: Field.allCases, selected: field, title: field.rawValue) {
                        focus = $0
                    }
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .navigationTitle("AI 引擎设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        do {
                            try aiConfig.save(draft, newKey: newKey.isEmpty ? nil : newKey, deleteKey: deleteKey)
                            dismiss()
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }
                    .disabled(checking != nil || (draft.engineMode == .cloudAPI && draft.endpoint == nil))
                }
            }
            .onAppear {
                aiConfig.refreshKeyStatus()
                draft = aiConfig.settings
                hasSavedKey = aiConfig.hasKey
                keyNotice = aiConfig.keyAccessError
            }
            .onDisappear { resetTest() }
            .task(id: isLocal && phase == .active ? refresh : nil) {
                device = nil
                guard isLocal && phase == .active else { return }
                let current = await DeviceAIStatus.check()
                guard !Task.isCancelled else { return }
                device = current
                feedback = feedback.filter { !$0.value.success || current.canTest($0.key) }
            }
            .onChange(of: draft) { _, _ in resetTest() }
            .onChange(of: newKey) { _, _ in resetTest() }
            .onChange(of: deleteKey) { _, _ in resetTest() }
            .onChange(of: draft.baseURL) { _, _ in
                newKey = ""
                deleteKey = false
                hasSavedKey = false
                keyNotice = nil
                do {
                    hasSavedKey = try aiConfig.hasSavedKey(for: draft)
                } catch {
                    keyNotice = error.localizedDescription
                }
            }
            .alert("未能更新 AI 设置", isPresented: Binding(
                get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
            )) {
                Button("继续编辑", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .alert("移除此接口的密钥？", isPresented: $confirmDelete) {
                Button("保存时移除", role: .destructive) {
                    newKey = ""
                    deleteKey = true
                }
                Button("取消", role: .cancel) {}
            }
            .alert("立即删除旧版未绑定密钥？", isPresented: $confirmDeleteLegacy) {
                Button("删除", role: .destructive) {
                    do { try aiConfig.deleteLegacyKey() }
                    catch { errorMessage = error.localizedDescription }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("删除后无法恢复，不会影响已绑定地址的新密钥。")
            }
        }
    }

    private var isLocal: Bool { draft.engineMode == .localOnDevice }

    private var tests: some View {
        Section {
            if isLocal {
                Text("仅在本机测试。文字使用「\(AIProbe.text.prompt)」，图片使用应用生成的蓝色方块。")
            } else {
                Text("点击即向上方地址发送一次测试，可能产生少量费用。使用当前填写的密钥，留空时只用该地址已保存的密钥。")
                Text("文字发送「\(AIProbe.text.prompt)」。图片发送应用生成的蓝色方块，询问主要颜色。")
                if deleteKey || (newKey.isEmpty && !hasSavedKey) {
                    Text("填写当前地址的密钥即可测试，无需先保存。")
                        .foregroundStyle(.secondary)
                }
            }
            testRow(.text)
            testRow(.vision)
            if checking != nil {
                Button("取消测试") { resetTest() }
            }
        } header: {
            Text("快速测试")
        } footer: {
            Text("测试不读取个人照片、健康或训练数据，不保存配置。测试后点右上角「保存」才会应用。")
        }
        .font(.subheadline)
    }

    private func testRow(_ kind: AIProbe) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                runTest(kind)
            } label: {
                HStack {
                    Label(
                        isLocal ? (kind == .text ? "测试本机文字" : "测试本机图片") :
                            (kind == .text ? "测试文本模型" : "测试视觉模型"),
                        systemImage: kind == .text ? "text.bubble" : "photo"
                    )
                    Spacer()
                    if checking == kind { ProgressView() }
                }
                .frame(minHeight: 34)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("ai.test.\(kind.rawValue)")
            .disabled(checking != nil || !canTest(kind))
            if let result = feedback[kind] {
                Label(result.text, systemImage: result.success ? "checkmark.circle.fill" : "exclamationmark.circle")
                    .font(.footnote)
                    .foregroundStyle(result.success ? WellbeingStyle.teal : AppTheme.failureRed)
            }
        }
    }

    private func canTest(_ kind: AIProbe) -> Bool {
        if isLocal { return device?.canTest(kind) == true }
        let model = kind == .text ? draft.textModel : draft.visionModel
        return !deleteKey && draft.endpoint != nil && (!newKey.isEmpty || hasSavedKey) &&
            !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func resetTest() {
        probeTask?.cancel()
        probeTask = nil
        checking = nil
        feedback = [:]
    }

    @MainActor
    private func runTest(_ kind: AIProbe) {
        guard checking == nil, canTest(kind) else { return }
        checking = kind
        feedback[kind] = nil
        let configuration = draft
        let key = newKey
        let removing = deleteKey
        probeTask = Task { @MainActor in
            let start = Date()
            let result: ProbeFeedback
            do {
                try Task.checkCancellation()
                let matched: Bool
                if configuration.engineMode == .localOnDevice {
                    matched = try await LocalAIProvider().probe(kind)
                } else {
                    let provider = try AIConfigurationStore.cloudProvider(
                        for: configuration, enteredKey: key, deletingKey: removing
                    )
                    matched = try await provider.probe(kind)
                }
                let elapsed = String(format: "%.1f", Date().timeIntervalSince(start))
                let label = kind == .text ? "文字回复正常" : "已识别测试色块"
                result = ProbeFeedback(
                    text: matched ? "\(label) · \(elapsed) 秒" : "已收到回复，但内容与预期不符。请核对模型能力。",
                    success: matched
                )
            } catch {
                result = ProbeFeedback(text: error.localizedDescription, success: false)
            }
            guard !Task.isCancelled else { return }
            feedback[kind] = result
            checking = nil
            probeTask = nil
            if configuration.engineMode == .localOnDevice { refresh += 1 }
        }
    }
}
