import SwiftData
import SwiftUI

struct AIImagePlanImportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var imageData: Data?
    @State private var extraNote = ""
    @State private var preparingImage = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var draft: TemplateDraft?
    @State private var didSave = false
    @State private var inputChanged = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("拍下手写计划，或从相册选择截图").font(.headline)
                            AIPhotoInput(imageData: $imageData, isPreparing: $preparingImage)
                            TextField("可补充图片里看不清的内容", text: $extraNote, axis: .vertical)
                                .textFieldStyle(.roundedBorder)
                            AIRequestButton(
                                title: "识别训练模板", userText: extraNote, imageData: imageData, replacesDraft: draft != nil,
                                isLoading: $isLoading, errorMessage: $errorMessage
                            ) { provider in
                                guard let imageData else { throw AIError.emptyInput }
                                draft = try await provider.importTemplateFromImage(text: extraNote, imageJPEGData: imageData)
                                inputChanged = false
                            }
                            .disabled(preparingImage || imageData == nil)
                        }
                        .glassCard()
                        .disabled(isLoading)
                        .onChange(of: imageData) { _, _ in
                            inputChanged = draft != nil
                            errorMessage = nil
                        }
                        .onChange(of: extraNote) { _, _ in
                            inputChanged = draft != nil
                            errorMessage = nil
                        }

                        if isLoading { AIThinkingCard(scene: .workoutPlan) }
                        if let errorMessage {
                            Text(verbatim: errorMessage).font(.footnote).foregroundStyle(AppTheme.failureRed)
                        }

                        ChangedDraftInputNotice(inputChanged: $inputChanged)
                            .disabled(isLoading || preparingImage)
                        if let editing = Binding($draft) {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("核对识别结果").font(.headline)
                                TemplateDraftEditor(draft: editing)
                                Button("确认保存为模板") { saveTemplate() }
                                    .buttonStyle(.borderedProminent)
                                    .frame(maxWidth: .infinity)
                            }
                            .glassCard()
                            .disabled(inputChanged || isLoading || didSave || preparingImage)
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("图片导入计划")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(DraftDismissal(hasUnsavedInput: draft != nil || imageData != nil || !extraNote.isEmpty))
        }
    }

    private func saveTemplate() {
        guard let draft, !didSave, !isLoading, !inputChanged else { return }
        do {
            try RecordStore.saveTemplate(draft, in: modelContext)
            didSave = true
            dismiss()
        } catch {
            errorMessage = "保存失败，草稿仍在。\(error.localizedDescription)"
        }
    }
}
