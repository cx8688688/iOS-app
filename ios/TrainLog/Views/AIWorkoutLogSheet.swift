import SwiftData
import SwiftUI

struct AIWorkoutLogSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var aiConfig: AIConfigurationStore

    @State private var rawText = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var draft: WorkoutDraft?
    @State private var showAISettings = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        inputCard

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

                        if draft != nil {
                            draftEditorSection
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("AI 随手记训练")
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
                .scrollContentBackground(.hidden)
                .frame(minHeight: 110)
                .padding(8)
                .background(AppTheme.elevatedSurface)
                .foregroundStyle(AppTheme.textPrimary)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Button {
                Task { await runParse() }
            } label: {
                HStack {
                    if isLoading {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "sparkles")
                    }
                    Text(isLoading ? "AI 整理中..." : "AI 整理为结构化草稿")
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(AppTheme.primaryAccent)
                .foregroundStyle(.black)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .disabled(isLoading || rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .buttonStyle(.plain)
        }
        .glassCard()
    }

    @ViewBuilder
    private var draftEditorSection: some View {
        if let currentDraft = draft {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("草稿预览（确认前可修改）")
                        .font(.headline)
                        .foregroundStyle(AppTheme.primaryAccent)
                    Spacer()
                }

                if !currentDraft.uncertainties.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("待确认提醒")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppTheme.warmupAmber)
                        ForEach(currentDraft.uncertainties, id: \.self) { note in
                            Text("• \(note)")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.warmupAmber.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                TextField("训练标题", text: Binding(
                    get: { draft?.title ?? "" },
                    set: { draft?.title = $0 }
                ))
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
                .padding(10)
                .background(AppTheme.elevatedSurface)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                ForEach(Array(currentDraft.exercises.enumerated()), id: \.element.id) { exIdx, exercise in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(exercise.name)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)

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
                    .background(AppTheme.elevatedSurface.opacity(0.6))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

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

    @MainActor
    private func runParse() async {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        let provider = aiConfig.makeProvider()
        do {
            let parsed = try await provider.parseWorkout(text: rawText, referenceDate: Date())
            draft = parsed
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveDraftToHistory() {
        guard let currentDraft = draft else { return }
        let session = AIDraftParser.makeWorkoutSession(from: currentDraft)
        modelContext.insert(session)
        try? modelContext.save()
        dismiss()
    }
}
