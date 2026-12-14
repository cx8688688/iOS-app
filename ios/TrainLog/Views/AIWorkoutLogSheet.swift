import SwiftData
import SwiftUI

struct AIWorkoutLogSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var rawText = ""
    @State private var recordedAt = Date()
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var draft: WorkoutDraft?
    @State private var showAISettings = false
    @State private var didSave = false
    @State private var inputChanged = false
    @StateObject private var speechRecognizer = SpeechRecognizerService()

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        inputCard
                            .disabled(isLoading)
                            .onChange(of: rawText) { _, _ in
                                inputChanged = draft != nil
                                errorMessage = nil
                            }

                        if isLoading {
                            AIThinkingCard(scene: .workoutLog)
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
                        if draft != nil {
                            draftEditorSection.disabled(inputChanged || isLoading || didSave)
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("AI 随手记训练")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(DraftDismissal(hasUnsavedInput: draft != nil || !rawText.isEmpty,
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

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("输入或使用键盘听写")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Button("填入示例") {
                    rawText = "今天练胸，杠铃卧推热身20公斤15次、40公斤8次，正式组60公斤做了8、8、6次。哑铃飞鸟两组各12次，重量忘了。"
                }
                .font(.caption)
                .foregroundStyle(AppTheme.workingBlue)
            }

            TextEditor(text: $rawText)
                .disabled(speechRecognizer.isRecording)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 110)
                .padding(8)
                .background(AppTheme.elevatedSurface)
                .foregroundStyle(AppTheme.textPrimary)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            HStack(spacing: 10) {
                Button {
                    let prefix = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
                    speechRecognizer.toggleRecording { transcript in
                        rawText = prefix.isEmpty ? transcript : prefix + "\n" + transcript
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
                    title: "AI 整理草稿", userText: rawText,
                    replacesDraft: draft != nil, beforeReview: { speechRecognizer.stopRecording() },
                    isLoading: $isLoading, errorMessage: $errorMessage
                ) { provider in
                    draft = try await provider.parseWorkout(text: rawText)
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
    }

    @ViewBuilder
    private var draftEditorSection: some View {
        if let editing = Binding($draft) {
            VStack(alignment: .leading, spacing: 14) {
                Text("核对已完成的训练").font(.headline)
                DraftWarnings(warnings: editing.wrappedValue.uncertainties)
                DatePicker("训练时间", selection: $recordedAt, in: ...Date(), displayedComponents: [.date, .hourAndMinute])
                    .font(.subheadline)
                Text("补记时请选实际训练日期。时间只在本机使用，不根据描述猜测时长。")
                    .font(.footnote).foregroundStyle(.secondary)
                TextField("训练标题", text: editing.title)
                    .font(.headline).textFieldStyle(.roundedBorder)
                TextField("训练备注", text: editing.notes, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                Text("保存时各组都会标记为已完成。请移除尚未完成的组，未知的重量和次数可以留空。")
                    .font(.footnote).foregroundStyle(.secondary)
                DraftExerciseList(exercises: editing.exercises, showRest: false)

                Button {
                    saveDraftToHistory()
                } label: {
                    Text("确认保存到训练历史")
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

    private func saveDraftToHistory() {
        guard let currentDraft = draft, !didSave, !isLoading, !inputChanged else { return }
        do {
            try RecordStore.saveWorkout(currentDraft, date: recordedAt, in: modelContext)
            didSave = true
            dismiss()
        } catch {
            errorMessage = "保存失败，草稿仍在。\(error.localizedDescription)"
        }
    }
}
