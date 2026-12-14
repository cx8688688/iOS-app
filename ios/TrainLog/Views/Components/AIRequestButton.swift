import SwiftUI

struct AIRequestButton: View {
    @EnvironmentObject private var config: AIConfigurationStore
    let title: String
    let userText: String
    var imageData: Data?
    var secondRequestText: String?
    var replacesDraft = false
    var beforeReview: () -> Void = {}
    @Binding var isLoading: Bool
    @Binding var errorMessage: String?
    let send: @MainActor (AIProvider) async throws -> Void

    @State private var reviewing = false
    @State private var showingSettings = false
    @State private var request: Task<Void, Never>?

    private var model: String {
        imageData == nil ? config.settings.textModel : config.settings.visionModel
    }

    var body: some View {
        Button {
            beforeReview()
            config.refreshKeyStatus()
            reviewing = true
        } label: {
            Label(isLoading ? "等待 AI 回复…" : title, systemImage: "sparkles")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 48)
                .padding(.horizontal, 8)
                .background(AppTheme.sunshineYellow)
                .foregroundStyle(AppTheme.textPrimary)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isLoading || (imageData == nil && userText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
        .sheet(isPresented: $reviewing) {
            NavigationStack {
                Form {
                    Section("发送到") {
                        if let endpoint = config.settings.endpoint, config.settings.engineMode == .cloudAPI {
                            Text(endpoint.url.absoluteString)
                                .font(.footnote)
                                .textSelection(.enabled)
                            Text("模型 · \(model.isEmpty ? "未设置" : model)")
                        }
                        if let problem = configurationProblem {
                            Text(problem).foregroundStyle(AppTheme.failureRed)
                        }
                        Button("检查 AI 设置") { showingSettings = true }
                    }

                    Section("本次提供的内容") {
                        if let imageData, let image = UIImage(data: imageData) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: .infinity, maxHeight: 220)
                                .accessibilityLabel("将发送的照片")
                        }
                        if !userText.isEmpty {
                            Text(verbatim: userText).textSelection(.enabled)
                        }
                        if let secondRequestText {
                            Text("另一次请求用于饮食建议").font(.headline)
                            Text(verbatim: secondRequestText).textSelection(.enabled)
                        }
                    }
                    Section {
                        if replacesDraft {
                            Text("生成成功后会替换当前草稿，包括你在草稿里手动修改的内容。")
                                .font(.footnote)
                        }
                        Button(replacesDraft ? "确认发送并重新生成" : "确认发送") { startRequest() }
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .disabled(configurationProblem != nil || isLoading)
                    } footer: {
                        Text("仅将上方内容和任务指令交给所选服务商。不会自动附加苹果健康数据、评分或历史记录。请检查照片和文字中的个人信息。")
                    }
                }
                .navigationTitle("发送前确认")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("取消") { reviewing = false }
                    }
                }
                .sheet(isPresented: $showingSettings) { AISettingsSheet() }
            }
        }
        .onDisappear { request?.cancel() }
    }

    private var configurationProblem: String? {
        if config.settings.engineMode != .cloudAPI { return AIError.localModelUnavailable.localizedDescription }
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
            let provider = try config.makeProvider()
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
