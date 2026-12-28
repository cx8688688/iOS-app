import SwiftData
import SwiftUI

struct MealCaptureSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
    @State private var inputChanged = false
    @State private var showDetailedEditor = false
    @State private var saving = false
    @State private var saved = false
    @State private var saveNotice: String?
    @State private var showAISettings = false
    @FocusState private var descriptionFocused: Bool

    init(targetDate: Date, manual: Bool = false) {
        self.targetDate = targetDate
        _manual = State(initialValue: manual)
        _manualForm = State(initialValue: MealForm(targetDate: min(targetDate, Date())))
    }

    private var hasUnsavedInput: Bool {
        !saved && (manualForm.hasContent || estimate != nil || !descriptionText.isEmpty || imageData != nil)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background
                ScrollViewReader { scroll in
                    ScrollView {
                        content
                            .padding()
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: estimate?.source.id) { _, id in
                        if id != nil {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                                scroll.scrollTo("meal.result", anchor: .top)
                            }
                        }
                    }
                }
            }
            .navigationTitle("记一餐")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(DraftDismissal(hasUnsavedInput: hasUnsavedInput, isSaving: saving || saved))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showAISettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("AI 设置")
                        .disabled(isLoading || saving || saved)
                }
            }
            .sheet(isPresented: $showAISettings) { AISettingsSheet() }
            .alert(saved ? "本机已保存" : "未能保存这餐", isPresented: Binding(
                get: { saveNotice != nil }, set: { if !$0 { saveNotice = nil } }
            )) {
                Button("好") { if saved { dismiss() } }
            } message: {
                Text(saveNotice ?? "")
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("记录方式", selection: $manual) {
                Text("拍照 / 文字").tag(false)
                Text("手动填写").tag(true)
            }
            .pickerStyle(.segmented)
            .disabled(isLoading || preparingImage || saving || saved)

            if manual {
                MealDraftEditor(form: $manualForm, saving: saving, onSave: saveMeal)
                    .disabled(saved)
            } else {
                inputCard
                if let form = Binding($estimate), !isLoading {
                    VStack(alignment: .leading, spacing: 12) {
                        ChangedDraftInputNotice(inputChanged: $inputChanged)
                        Group {
                            if let draft = form.wrappedValue.edited, !showDetailedEditor {
                                quickResultCard(form: form, draft: draft)
                            } else {
                                Button("返回估算结果") { showDetailedEditor = false }
                                    .frame(minHeight: 44)
                                    .disabled(form.wrappedValue.edited == nil)
                                MealDraftEditor(form: form, saving: saving, onSave: saveMeal)
                            }
                        }
                        .disabled(inputChanged || preparingImage || saving || saved)
                    }
                    .id("meal.result")
                }
            }
        }
    }

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if isLoading {
                MealScanningCard(imageData: imageData)
            } else {
                Text("拍照或描述这餐").font(.headline)
                AIPhotoInput(imageData: $imageData, isPreparing: $preparingImage)
                TextField("例如：牛肉面一碗，汤只喝一半", text: $descriptionText, axis: .vertical)
                    .lineLimit(2...4)
                    .accessibilityLabel("饮食描述")
                    .accessibilityIdentifier("meal.description")
                    .focused($descriptionFocused)
                    .padding(12)
                    .background(AppTheme.elevatedSurface, in: RoundedRectangle(cornerRadius: 12))
            }
            if let errorMessage, !isLoading {
                VStack(alignment: .leading, spacing: 6) {
                    Label("未能估算这餐", systemImage: "exclamationmark.circle")
                        .font(.subheadline.weight(.semibold))
                    Text(verbatim: errorMessage).font(.footnote)
                    Text("原输入已保留。可以重新估算，或切换到手动填写。")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .accessibilityIdentifier("meal.estimate.error")
            }
            AIRequestButton(
                title: estimate == nil ? "估算这餐热量" : "重新估算这餐",
                userText: descriptionText, imageData: imageData, replacesDraft: estimate != nil,
                beforeReview: { descriptionFocused = false }, cancellationTitle: "取消估算",
                isLoading: $isLoading, errorMessage: $errorMessage
            ) { provider in
                let result = try await provider.estimateMeal(text: descriptionText, imageJPEGData: imageData)
                try Task.checkCancellation()
                estimate = MealForm(source: result, targetDate: estimate?.timestamp ?? min(targetDate, Date()))
                inputChanged = false
                showDetailedEditor = false
            }
            .disabled(preparingImage)
        }
        .glassCard()
        .disabled(saving || saved)
        .onChange(of: imageData) { _, _ in
            errorMessage = nil
            inputChanged = estimate != nil
        }
        .onChange(of: descriptionText) { _, _ in
            errorMessage = nil
            inputChanged = estimate != nil
        }
    }

    private func quickResultCard(form: Binding<MealForm>, draft: MealDraft) -> some View {
        let totalKcal = Int(draft.totalKcal.rounded())

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("估算结果")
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

            DatePicker("用餐时间", selection: form.timestamp, in: ...Date(), displayedComponents: [.date, .hourAndMinute])
                .font(.subheadline)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { macroTiles(draft) }
                VStack(spacing: 6) { macroTiles(draft) }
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

            DraftWarnings(warnings: draft.uncertainties)
            if !draft.notes.isEmpty { Text(verbatim: draft.notes).font(.footnote) }
            Text("请核对食物和份量。— 表示这餐的营养素数据不完整。")
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)

            Button { showDetailedEditor = true } label: {
                Label("修改份量和明细", systemImage: "pencil")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)

            Button {
                saveMeal(draft, timestamp: form.wrappedValue.timestamp)
            } label: {
                Text(saving ? "正在保存…" : "保存这餐")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(AppTheme.sunshineYellow)
                    .foregroundStyle(AppTheme.textPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(LiquidPressButtonStyle())
            .accessibilityIdentifier("meal.save")
        }
        .glassCard(padding: 18)
    }

    @ViewBuilder
    private func macroTiles(_ draft: MealDraft) -> some View {
        macroTile(title: "蛋白质", values: draft.items.map(\.proteinG), color: AppTheme.primaryAccent)
        macroTile(title: "碳水", values: draft.items.map(\.carbsG), color: AppTheme.workingBlue)
        macroTile(title: "脂肪", values: draft.items.map(\.fatG), color: AppTheme.warmupAmber)
    }

    private func macroTile(title: String, values: [Double?], color: Color) -> some View {
        let known = values.compactMap { $0 }
        let text = known.count == values.count ? "\(Int(known.reduce(0, +).rounded())) g" : "—"
        return VStack(spacing: 4) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
            Text(text)
                .font(.headline.weight(.bold).monospacedDigit())
                .foregroundStyle(color)
        }
        .fixedSize(horizontal: true, vertical: false)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(color.opacity(0.09), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(known.count == values.count ? text : "数据不完整")
    }

    private func saveMeal(_ draft: MealDraft, timestamp: Date) {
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
                    saveNotice = "苹果健康写入失败。本机已有这餐，无需重复记录。"
                }
                saving = false
            }
        } catch {
            saving = false
            saveNotice = "草稿已保留，可以重试。\(error.localizedDescription)"
        }
    }
}
