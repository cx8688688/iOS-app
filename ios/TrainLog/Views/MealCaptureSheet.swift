import SwiftData
import SwiftUI

struct MealCaptureSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var config: AIConfigurationStore
    @EnvironmentObject private var healthKit: HealthKitService

    let targetDate: Date
    @State private var manual: Bool
    @State private var descriptionText = ""
    @State private var imageData: Data?
    @State private var preparingImage = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var manualForm: MealForm
    @State private var estimate: MealForm?
    @State private var showDetailedEditor = false
    @State private var saving = false
    @State private var saved = false
    @State private var saveNotice: String?
    @State private var showAISettings = false
    @State private var requestTask: Task<Void, Never>?

    init(targetDate: Date, manual: Bool = false) {
        self.targetDate = targetDate
        _manual = State(initialValue: manual)
        _manualForm = State(initialValue: MealForm(targetDate: min(targetDate, Date())))
    }

    private var hasUnsavedInput: Bool {
        manualForm.hasContent || estimate != nil || !descriptionText.isEmpty || imageData != nil
    }

    private var canEstimate: Bool {
        !isLoading && !preparingImage && !saving &&
        (imageData != nil || !descriptionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Picker("记录方式", selection: $manual) {
                            Text("拍照 / 文字").tag(false)
                            Text("手动填写").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .disabled(isLoading || preparingImage || saving)

                        if !manual {
                            if isLoading {
                                MealScanningCard(imageData: imageData)
                                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
                            } else {
                                inputCard
                            }

                            if let errorMessage {
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundStyle(AppTheme.failureRed)
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(verbatim: errorMessage)
                                            .font(.footnote)
                                            .foregroundStyle(AppTheme.textPrimary)
                                        Button("检查 AI 设置") { showAISettings = true }
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(AppTheme.workingBlue)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .glassCard(padding: 14)
                            }
                        }

                        if manual {
                            MealDraftEditor(form: $manualForm, saving: $saving)
                        } else if let formBinding = Binding($estimate), !isLoading {
                            if showDetailedEditor {
                                MealDraftEditor(form: formBinding, saving: $saving)
                                    .id(formBinding.wrappedValue.source.id)
                            } else {
                                quickResultCard(form: formBinding)
                                    .transition(.move(edge: .bottom).combined(with: .opacity))
                            }
                        }
                    }
                    .padding()
                    .animation(.spring(response: 0.4, dampingFraction: 0.85), value: isLoading)
                    .animation(.spring(response: 0.4, dampingFraction: 0.85), value: estimate != nil)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("记一餐")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(DraftDismissal(hasUnsavedInput: hasUnsavedInput, isSaving: saving))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showAISettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("AI 设置")
                        .disabled(isLoading || saving)
                }
            }
            .sheet(isPresented: $showAISettings) { AISettingsSheet() }
            .onDisappear { requestTask?.cancel() }
            .alert(saved ? "本机已保存" : "未能保存这餐", isPresented: Binding(
                get: { saveNotice != nil }, set: { if !$0 { saveNotice = nil } }
            )) {
                Button("好") { if saved { dismiss() } }
            } message: {
                Text(saveNotice ?? "")
            }
        }
    }

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("拍张照或说一句，秒算热量").font(.headline)
            AIPhotoInput(imageData: $imageData, isPreparing: $preparingImage)
            TextField("补充一句（可选），如：牛肉面剩一半", text: $descriptionText, axis: .vertical)
                .lineLimit(2...4)
                .accessibilityLabel("饮食描述")
                .padding(12)
                .background(AppTheme.elevatedSurface, in: RoundedRectangle(cornerRadius: 12))

            Button {
                startDirectEstimate()
            } label: {
                Label(estimate == nil ? "估算这餐热量" : "重新识别热量", systemImage: "sparkles")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(canEstimate ? AppTheme.sunshineYellow : AppTheme.elevatedSurface)
                    .foregroundStyle(canEstimate ? AppTheme.textPrimary : AppTheme.textTertiary)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(LiquidPressButtonStyle())
            .disabled(!canEstimate)
        }
        .glassCard()
        .disabled(isLoading || saving)
        .onChange(of: imageData) { _, _ in
            errorMessage = nil
        }
        .onChange(of: descriptionText) { _, _ in
            errorMessage = nil
        }
    }

    private func quickResultCard(form: Binding<MealForm>) -> some View {
        let current = form.wrappedValue
        let draft = current.edited ?? current.source
        let totalKcal = Int(draft.totalKcal.rounded())
        let totalProtein = draft.items.reduce(0.0) { $0 + max(0, $1.proteinG ?? 0) }
        let totalCarbs = draft.items.reduce(0.0) { $0 + max(0, $1.carbsG ?? 0) }
        let totalFat = draft.items.reduce(0.0) { $0 + max(0, $1.fatG ?? 0) }

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("识别结果")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(totalKcal)")
                            .font(.system(size: 40, weight: .black, design: .rounded).monospacedDigit())
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("千卡")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }

                Spacer()

                Picker("餐次", selection: form.mealType) {
                    ForEach(MealType.allCases) { type in
                        Text(type.displayName).tag(type)
                    }
                }
                .pickerStyle(.menu)
                .tint(AppTheme.workingBlue)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(AppTheme.elevatedSurface, in: Capsule())
            }

            // Clean 3-column macro summary cards (Protein / Carbs / Fat)
            HStack(spacing: 10) {
                macroTile(title: "蛋白质", grams: totalProtein, color: AppTheme.primaryAccent)
                macroTile(title: "碳水", grams: totalCarbs, color: AppTheme.workingBlue)
                macroTile(title: "脂肪", grams: totalFat, color: AppTheme.warmupAmber)
            }

            VStack(spacing: 8) {
                ForEach(draft.items) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            if !item.portion.isEmpty {
                                Text(item.portion)
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                        }
                        Spacer()
                        Text("\(Int(item.kcal.rounded())) kcal")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                    .padding(.vertical, 4)
                }
            }

            Button {
                saveQuickEstimate(draft: draft, timestamp: current.timestamp)
            } label: {
                Text(saving ? "正在记入…" : "一键保存这餐")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(AppTheme.sunshineYellow)
                    .foregroundStyle(AppTheme.textPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(LiquidPressButtonStyle())
            .accessibilityIdentifier("meal.save")
            .disabled(saving || saved)

            HStack {
                Spacer()
                Button("需要微调份量或明细？") {
                    withAnimation { showDetailedEditor = true }
                }
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
                Spacer()
            }
        }
        .glassCard(padding: 18)
    }

    private func macroTile(title: String, grams: Double, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
            Text(grams > 0 ? "\(Int(grams.rounded())) g" : "--")
                .font(.headline.weight(.bold).monospacedDigit())
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(color.opacity(0.09), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @MainActor
    private func startDirectEstimate() {
        guard canEstimate else { return }
        if config.settings.engineMode == .cloudAPI {
            config.refreshKeyStatus()
        }
        errorMessage = nil
        showDetailedEditor = false

        do {
            let provider = try config.makeProvider(cloudForThisRequest: false)
            isLoading = true
            let textToSend = descriptionText
            let photoToSend = imageData
            requestTask?.cancel()
            requestTask = Task { @MainActor in
                defer { isLoading = false }
                do {
                    let result = try await provider.estimateMeal(text: textToSend, imageJPEGData: photoToSend)
                    try Task.checkCancellation()
                    estimate = MealForm(source: result, targetDate: estimate?.timestamp ?? min(targetDate, Date()))
                } catch is CancellationError {
                    return
                } catch {
                    if !Task.isCancelled {
                        errorMessage = error.localizedDescription
                    }
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveQuickEstimate(draft: MealDraft, timestamp: Date) {
        guard !saving, !saved else { return }
        saving = true
        do {
            let entry = try RecordStore.saveMeal(draft, date: timestamp, in: modelContext)
            saved = true
            let id = entry.id
            let kcal = entry.totalKcal
            let date = entry.loggedAt
            Task { @MainActor in
                do {
                    try await healthKit.saveDietaryEnergy(mealID: id, kcal: kcal, date: date)
                    dismiss()
                } catch {
                    saveNotice = "苹果健康写入失败，本机已保存，无需重复记录。"
                }
                saving = false
            }
        } catch {
            saving = false
            saveNotice = "保存失败，请重试。\(error.localizedDescription)"
        }
    }
}
