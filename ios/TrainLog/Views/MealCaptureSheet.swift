import SwiftUI

struct MealCaptureSheet: View {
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
    @State private var saving = false
    @State private var showAISettings = false

    init(targetDate: Date, manual: Bool = false) {
        self.targetDate = targetDate
        _manual = State(initialValue: manual)
        _manualForm = State(initialValue: MealForm(targetDate: min(targetDate, Date())))
    }

    private var hasUnsavedInput: Bool {
        manualForm.hasContent || estimate != nil || !descriptionText.isEmpty || imageData != nil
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
                            inputCard
                            if isLoading { AIThinkingCard(scene: .mealCalorie) }
                            if let errorMessage {
                                Text(verbatim: errorMessage).font(.footnote).foregroundStyle(AppTheme.failureRed)
                            }
                        }
                        if manual {
                            MealDraftEditor(form: $manualForm, saving: $saving)
                        } else if let form = Binding($estimate) {
                            ChangedDraftInputNotice(inputChanged: $inputChanged)
                                .disabled(isLoading || preparingImage)
                            MealDraftEditor(form: form, saving: $saving)
                                .id(form.wrappedValue.source.id)
                                .disabled(inputChanged || isLoading || preparingImage)
                        }
                        if (manual ? estimate != nil : manualForm.hasContent) {
                            Text("另一种方式也有草稿。保存当前这餐后，另一份草稿将不再保留。")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .padding()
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
        }
    }

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("这顿吃了什么？").font(.headline)
            AIPhotoInput(imageData: $imageData, isPreparing: $preparingImage)
            TextField("例如，午餐一碗牛肉面，汤剩一半", text: $descriptionText, axis: .vertical)
                .lineLimit(2...6)
                .accessibilityLabel("饮食描述")
                .padding(12)
                .background(AppTheme.elevatedSurface, in: RoundedRectangle(cornerRadius: 12))
            if estimate != nil {
                Text("重新估算成功后会替换当前识别草稿，包括手动修改的数值。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            AIRequestButton(
                title: estimate == nil ? "估算这餐热量" : "重新估算这餐", userText: descriptionText, imageData: imageData,
                replacesDraft: estimate != nil,
                isLoading: $isLoading, errorMessage: $errorMessage
            ) { provider in
                let result = try await provider.estimateMeal(text: descriptionText, imageJPEGData: imageData)
                try Task.checkCancellation()
                estimate = MealForm(source: result, targetDate: estimate?.timestamp ?? min(targetDate, Date()))
                inputChanged = false
            }
            .disabled(preparingImage)
        }
        .glassCard()
        .disabled(isLoading || saving)
        .onChange(of: imageData) { _, _ in
            inputChanged = estimate != nil
            errorMessage = nil
        }
        .onChange(of: descriptionText) { _, _ in
            inputChanged = estimate != nil
            errorMessage = nil
        }
    }
}
