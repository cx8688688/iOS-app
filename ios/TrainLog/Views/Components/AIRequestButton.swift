import SwiftUI

struct AIRequestButton: View {
    @EnvironmentObject private var config: AIConfigurationStore
    let title: String
    let userText: String
    var imageData: Data?
    var secondRequestText: String?
    var replacesDraft = false
    var beforeReview: () -> Void = {}
    var cancellationTitle: String? = nil
    @Binding var isLoading: Bool
    @Binding var errorMessage: String?
    let send: @MainActor (AIProvider) async throws -> Void

    @State private var reviewing = false
    @State private var showingSettings = false
    @State private var cloudOnce = false
    @State private var device: DeviceAIStatus.Capabilities?

    private var usesDevice: Bool { config.settings.engineMode == .localOnDevice && !cloudOnce }
    @State private var request: Task<Void, Never>?

    private var model: String {
        imageData == nil ? config.settings.textModel : config.settings.visionModel
    }

    var body: some View {
        Button {
            if isLoading {
                request?.cancel()
                return
            }
            beforeReview()
            cloudOnce = false
            device = nil
            if config.settings.engineMode == .cloudAPI { config.refreshKeyStatus() }
            reviewing = true
        } label: {
            Label(isLoading ? cancellationTitle ?? "等待 AI 回复…" : title,
                  systemImage: isLoading && cancellationTitle != nil ? "xmark" : "sparkles")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 48)
                .padding(.horizontal, 8)
                .background(AppTheme.sunshineYellow)
                .foregroundStyle(AppTheme.textPrimary)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isLoading ? cancellationTitle == nil :
            imageData == nil && userText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        .sheet(isPresented: $reviewing) {
            NavigationStack {
                Form {
                    Section(usesDevice ? "在本机处理" : "发送到") {
                        if usesDevice {
                            Label("Apple 智能 · 本机", systemImage: "iphone")
                                .font(.headline)
                        } else if let endpoint = config.settings.endpoint {
                            Text(endpoint.url.absoluteString)
                                .font(.footnote)
                                .textSelection(.enabled)
                            Text("模型 · \(model.isEmpty ? "未设置" : model)")
                        }
                        if let problem = configurationProblem {
                            if usesDevice && device == nil {
                                ProgressView(problem)
                            } else {
                                Text(problem).foregroundStyle(AppTheme.failureRed)
                            }
                        }
                        if config.settings.engineMode == .localOnDevice {
                            if usesDevice && (configurationProblem != nil || errorMessage != nil) {
                                Button("仅这次改用云端，先检查发送内容") {
                                    config.refreshKeyStatus()
                                    cloudOnce = true
                                }
                            } else if cloudOnce {
                                Button("取消本次云端选择") { cloudOnce = false }
                            }
                        }
                        Button("检查 AI 设置") { showingSettings = true }
                    }

                    Section("本次提供的内容") {
                        if let imageData, let image = UIImage(data: imageData) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: .infinity, maxHeight: 220)
                                .accessibilityLabel(usesDevice ? "将由本机处理的照片" : "将发送的照片")
                        }
                        if !userText.isEmpty {
                            Text(verbatim: userText).textSelection(.enabled)
                        }
                        if let secondRequestText {
                            Text("另一次生成用于饮食建议").font(.headline)
                            Text(verbatim: secondRequestText).textSelection(.enabled)
                        }
                    }
                    Section {
                        if replacesDraft {
                            Text("生成成功后会替换当前草稿，包括你在草稿里手动修改的内容。")
                                .font(.footnote)
                        }
                        Button(confirmTitle) { startRequest() }
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .disabled(configurationProblem != nil || isLoading)
                    } footer: {
                        Text(usesDevice
                            ? "仅在本机处理上方内容和任务指令，处理失败不会转发到云端。苹果健康、评分和历史记录不会附加。"
                            : "仅将上方内容和任务指令交给所选服务商。不会自动附加苹果健康数据、评分或历史记录。请检查照片和文字中的个人信息。")
                    }
                }
                .navigationTitle(usesDevice ? "本机生成前确认" : "发送前确认")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("取消") { reviewing = false }
                    }
                }
                .sheet(isPresented: $showingSettings, onDismiss: {
                    if config.settings.engineMode == .cloudAPI { config.refreshKeyStatus() }
                    cloudOnce = false
                }) { AISettingsSheet() }
                .task(id: usesDevice && !showingSettings) {
                    device = nil
                    guard usesDevice && !showingSettings else { return }
                    let current = await DeviceAIStatus.check()
                    if !Task.isCancelled { device = current }
                }
            }
        }
        .onDisappear { request?.cancel() }
    }

    private var confirmTitle: String {
        if usesDevice { return replacesDraft ? "确认在本机重新生成" : "确认在本机生成" }
        if cloudOnce { return "确认仅这次发送到云端" }
        return replacesDraft ? "确认发送并重新生成" : "确认发送"
    }

    private var configurationProblem: String? {
        if usesDevice {
            guard let device else { return "正在检查本机模型…" }
            if device.status != .ready { return device.status.message }
            return imageData != nil && !device.images ? AIError.localImageUnsupported.localizedDescription : nil
        }
        if config.settings.endpoint == nil { return AIError.invalidBaseURL.localizedDescription }
        if let keyError = config.keyAccessError { return keyError }
        if !config.hasKey { return AIError.missingAPIKey.localizedDescription }
        guard model.isEmpty else { return nil }
        return (imageData == nil ? AIError.missingTextModel : AIError.missingVisionModel).localizedDescription
    }

    @MainActor
    private func startRequest() {
        guard !isLoading, configurationProblem == nil else { return }
        reviewing = false
        errorMessage = nil
        do {
            let provider = try config.makeProvider(cloudForThisRequest: cloudOnce)
            isLoading = true
            request = Task { @MainActor in
                defer { isLoading = false }
                do {
                    try Task.checkCancellation()
                    try await send(provider)
                } catch is CancellationError {
                    return
                } catch {
                    if !Task.isCancelled { errorMessage = error.localizedDescription }
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
