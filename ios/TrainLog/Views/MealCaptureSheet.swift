import SwiftUI

struct MealCaptureSheet: View {
    @Environment(\.dismiss) private var dismiss
    let targetDate: Date
    @State private var manual: Bool
    @State private var descriptionText = ""
    @State private var imageData: Data?
    @State private var preparingImage = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var draft: MealDraft?
    @State private var showAISettings = false

    init(targetDate: Date, manual: Bool = false) {
        self.targetDate = targetDate
        _manual = State(initialValue: manual)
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
                        .disabled(isLoading || preparingImage)
                        if !manual {
                            inputCard
                            if isLoading { AIThinkingCard(scene: .mealCalorie) }
                            if let errorMessage {
                                Text(verbatim: errorMessage).font(.footnote).foregroundStyle(AppTheme.failureRed)
                            }
                        }
                        if manual {
                            MealDraftEditor(source: MealDraft(
                                mealType: .lunch, items: [], notes: "", uncertainties: [], rawInput: ""
                            ), targetDate: targetDate)
                        } else if let draft {
                            MealDraftEditor(source: draft, targetDate: targetDate)
                                .id(draft.id)
                                .disabled(isLoading || preparingImage)
                        }
                    }
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("记一餐")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("关闭") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button { showAISettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("AI 设置")
                        .disabled(isLoading)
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
            AIRequestButton(
                title: "估算这餐热量", userText: descriptionText, imageData: imageData,
                isLoading: $isLoading, errorMessage: $errorMessage
            ) { provider in
                draft = try await provider.estimateMeal(text: descriptionText, imageJPEGData: imageData)
            }
            .disabled(preparingImage)
        }
        .glassCard()
        .disabled(isLoading)
        .onChange(of: imageData) { _, _ in
            draft = nil
            errorMessage = nil
        }
        .onChange(of: descriptionText) { _, _ in
            draft = nil
            errorMessage = nil
        }
    }
}
