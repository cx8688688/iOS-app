import SwiftData
import SwiftUI

struct AITemplateGeneratorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var aiConfig: AIConfigurationStore

    @State private var promptText = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var draft: TemplateDraft?
    @State private var showAISettings = false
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
                                .scrollContentBackground(.hidden)
                                .frame(minHeight: 110)
                                .padding(8)
                                .background(AppTheme.elevatedSurface)
                                .foregroundStyle(AppTheme.textPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                            HStack(spacing: 10) {
                                Button {
                                    speechRecognizer.toggleRecording { transcript in
                                        promptText = transcript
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

                                Button {
                                    speechRecognizer.stopRecording()
                                    Task { await generate() }
                                } label: {
                                    HStack {
                                        if isLoading {
                                            ProgressView().tint(.white)
                                        } else {
                                            Image(systemName: "sparkles")
                                        }
                                        Text(isLoading ? "生成中..." : "AI 生成模板")
                                    }
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(AppTheme.primaryAccent)
                                    .foregroundStyle(.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .disabled(isLoading || promptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                                .buttonStyle(.plain)
                            }

                            if let speechErr = speechRecognizer.errorMessage {
                                Text(speechErr)
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.warmupAmber)
                            }
                        }
                        .glassCard()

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

                        if let currentDraft = draft {
                            VStack(alignment: .leading, spacing: 14) {
                                Text("模板预览（保存前可调整）")
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.primaryAccent)

                                TextField("模板名称", text: Binding(
                                    get: { draft?.name ?? "" },
                                    set: { draft?.name = $0 }
                                ))
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)
                                .padding(10)
                                .background(AppTheme.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                ForEach(Array(currentDraft.exercises.enumerated()), id: \.element.id) { exIdx, exercise in
                                    VStack(alignment: .leading, spacing: 8) {
                                        HStack {
                                            Text(exercise.name)
                                                .font(.subheadline.weight(.bold))
                                                .foregroundStyle(AppTheme.textPrimary)
                                            Spacer()
                                            Text("休息 \(exercise.defaultRestSeconds)s")
                                                .font(.caption.monospacedDigit())
                                                .foregroundStyle(AppTheme.workingBlue)
                                        }

                                        ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { setIdx, set in
                                            HStack(spacing: 8) {
                                                SetTypeBadgeButton(type: set.type) {
                                                    draft?.exercises[exIdx].sets[setIdx].type = set.type.next()
                                                }

                                                OptionalWeightField(weight: Binding(
                                                    get: { draft?.exercises[exIdx].sets[setIdx].weightKg },
                                                    set: { draft?.exercises[exIdx].sets[setIdx].weightKg = $0 }
                                                ))

                                                OptionalRepsField(reps: Binding(
                                                    get: { draft?.exercises[exIdx].sets[setIdx].reps },
                                                    set: { draft?.exercises[exIdx].sets[setIdx].reps = $0 }
                                                ))
                                            }
                                        }
                                    }
                                    .padding(12)
                                    .background(AppTheme.elevatedSurface.opacity(0.7))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }

                                Button {
                                    saveTemplate()
                                } label: {
                                    Text("确认保存为训练模板")
                                        .font(.headline)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .background(AppTheme.primaryAccent)
                                        .foregroundStyle(.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                            .glassCard()
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("AI 制作训练模板")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAISettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .foregroundStyle(AppTheme.workingBlue)
                    }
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

    @MainActor
    private func generate() async {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        let provider = aiConfig.makeProvider()
        do {
            let result = try await provider.generateTemplate(prompt: promptText)
            draft = result
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveTemplate() {
        guard let currentDraft = draft else { return }
        let template = AIDraftParser.makeWorkoutTemplate(from: currentDraft)
        modelContext.insert(template)
        try? modelContext.save()
        dismiss()
    }
}
