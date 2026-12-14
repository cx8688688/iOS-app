import SwiftData
import SwiftUI

struct AITemplateGeneratorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var promptText = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var draft: TemplateDraft?
    @State private var showAISettings = false
    @State private var didSave = false
    @State private var inputChanged = false
    @StateObject private var speechRecognizer = SpeechRecognizerService()

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background

                ScrollView {
                    VStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("用语音听写或文字描述你的训练模板")
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                                Button("填入示例") {
                                    promptText = "帮我建一个练胸模板：杠铃平板卧推2组热身（20公斤15次、40公斤8次）+3组正式60公斤8次，休息120秒；上斜哑铃卧推3组正式22.5公斤10次+1组递减17.5公斤12次，休息90秒。"
                                }
                                .font(.caption)
                                .foregroundStyle(AppTheme.workingBlue)
                            }

                            TextEditor(text: $promptText)
                                .disabled(speechRecognizer.isRecording)
                                .scrollContentBackground(.hidden)
                                .frame(minHeight: 110)
                                .padding(8)
                                .background(AppTheme.elevatedSurface)
                                .foregroundStyle(AppTheme.textPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                            HStack(spacing: 10) {
                                Button {
                                    let prefix = promptText.trimmingCharacters(in: .whitespacesAndNewlines)
                                    speechRecognizer.toggleRecording { transcript in
                                        promptText = prefix.isEmpty ? transcript : prefix + "\n" + transcript
                                    }
                                } label: {
                                    Label(speechRecognizer.isRecording ? "停止语音" : "语音输入", systemImage: speechRecognizer.isRecording ? "stop.circle.fill" : "mic.fill")
                                        .font(.subheadline.weight(.semibold))
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 12)
                                        .background(speechRecognizer.isRecording ? AppTheme.failureRed : AppTheme.elevatedSurface)
                                        .foregroundStyle(speechRecognizer.isRecording ? .white : AppTheme.workingBlue)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)

                                AIRequestButton(
                                    title: "AI 生成模板", userText: promptText,
                                    replacesDraft: draft != nil, beforeReview: { speechRecognizer.stopRecording() },
                                    isLoading: $isLoading, errorMessage: $errorMessage
                                ) { provider in
                                    draft = try await provider.generateTemplate(prompt: promptText)
                                    inputChanged = false
                                }
                            }

                            if let speechErr = speechRecognizer.errorMessage {
                                Text(speechErr)
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.warmupAmber)
                            }
                        }
                        .glassCard()
                        .disabled(isLoading)
                        .onChange(of: promptText) { _, _ in
                            inputChanged = draft != nil
                            errorMessage = nil
                        }

                        if isLoading {
                            AIThinkingCard(scene: .workoutPlan)
                        }

                        if let errorMessage {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(AppTheme.failureRed)
                                Text(errorMessage)
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                            }
                            .glassCard()
                        }

                        ChangedDraftInputNotice(inputChanged: $inputChanged)
                            .disabled(isLoading)
                        if let editing = Binding($draft) {
                            VStack(alignment: .leading, spacing: 14) {
                                Text("模板预览").font(.headline)
                                TemplateDraftEditor(draft: editing)
                                Button("确认保存为训练模板") { saveTemplate() }
                                    .buttonStyle(.borderedProminent)
                                    .frame(maxWidth: .infinity)
                            }
                            .glassCard()
                            .disabled(inputChanged || isLoading || didSave)
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("AI 制作训练模板")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(DraftDismissal(hasUnsavedInput: draft != nil || !promptText.isEmpty,
                                      beforeClose: { speechRecognizer.stopRecording() }))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        speechRecognizer.stopRecording()
                        showAISettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .foregroundStyle(AppTheme.workingBlue)
                    }
                    .accessibilityLabel("AI 设置")
                    .disabled(isLoading)
                }
            }
            .sheet(isPresented: $showAISettings) {
                AISettingsSheet()
            }
            .onDisappear {
                speechRecognizer.stopRecording()
            }
        }
    }

    private func saveTemplate() {
        guard let currentDraft = draft, !didSave, !isLoading, !inputChanged else { return }
        do {
            try RecordStore.saveTemplate(currentDraft, in: modelContext)
            didSave = true
            dismiss()
        } catch {
            errorMessage = "保存失败，草稿仍在。\(error.localizedDescription)"
        }
    }
}
