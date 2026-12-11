import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct AIImagePlanImportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var aiConfig: AIConfigurationStore
    @EnvironmentObject private var watchSync: WatchSyncManager

    @Query(sort: \WorkoutTemplate.updatedAt, order: .reverse) private var allTemplates: [WorkoutTemplate]

    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImageData: Data?
    @State private var extraNote = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var draft: TemplateDraft?

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background

                ScrollView {
                    VStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("上传手写训练计划或截图，自动转为模板")
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)

                            PhotosPicker(selection: $selectedItem, matching: .images) {
                                HStack {
                                    Image(systemName: selectedImageData == nil ? "photo.badge.plus" : "checkmark.circle.fill")
                                        .foregroundStyle(selectedImageData == nil ? AppTheme.workingBlue : AppTheme.primaryAccent)
                                    Text(selectedImageData == nil ? "选择计划图片 / 手写照片" : "已选择图片（点击更换）")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                    Spacer()
                                }
                                .padding(14)
                                .background(AppTheme.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }

                            TextField("补充说明（可选，如：帮我给第一个动作加2组热身）", text: $extraNote)
                                .padding(10)
                                .background(AppTheme.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                            Button {
                                Task { await runImport() }
                            } label: {
                                HStack {
                                    if isLoading { ProgressView().tint(.black) }
                                    else { Image(systemName: "viewfinder") }
                                    Text(isLoading ? "视觉模型识别中..." : "识别并生成训练模板")
                                }
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(AppTheme.sunshineYellow)
                                .foregroundStyle(AppTheme.textPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .disabled(isLoading || selectedImageData == nil)
                            .buttonStyle(.plain)
                        }
                        .glassCard()

                        if isLoading {
                            AIThinkingCard(scene: .workoutPlan)
                        }

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.caption)
                                .foregroundStyle(AppTheme.failureRed)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .glassCard()
                        }

                        if let currentDraft = draft {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("识别结果预览")
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.primaryAccent)

                                TextField("模板名称", text: Binding(
                                    get: { draft?.name ?? "" },
                                    set: { draft?.name = $0 }
                                ))
                                .font(.headline)
                                .padding(10)
                                .background(AppTheme.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                ForEach(currentDraft.exercises) { ex in
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("\(ex.name) · 休息 \(ex.defaultRestSeconds)s")
                                            .font(.subheadline.weight(.semibold))
                                        Text(ex.sets.map { "\($0.type.shortLabel) \($0.weightKg.map { String(format: "%.0fkg", $0) } ?? "--")×\($0.reps.map(String.init) ?? "--")" }.joined(separator: "  "))
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(AppTheme.textSecondary)
                                    }
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(AppTheme.elevatedSurface)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }

                                Button {
                                    saveTemplate(currentDraft)
                                } label: {
                                    Text("保存为模板并同步手表")
                                        .font(.headline)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 13)
                                        .background(AppTheme.primaryAccent)
                                        .foregroundStyle(.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                            .glassCard()
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("图片 / 手写计划导入")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            .onChange(of: selectedItem) { _, newItem in
                Task {
                    guard let newItem,
                          let raw = try? await newItem.loadTransferable(type: Data.self),
                          let uiImage = UIImage(data: raw),
                          let jpeg = uiImage.jpegData(compressionQuality: 0.7) else {
                        return
                    }
                    await MainActor.run {
                        selectedImageData = jpeg
                    }
                }
            }
        }
    }

    @MainActor
    private func runImport() async {
        guard let imageData = selectedImageData else { return }
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        do {
            draft = try await aiConfig.makeProvider().importTemplateFromImage(
                text: extraNote.isEmpty ? nil : extraNote,
                imageJPEGData: imageData
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveTemplate(_ currentDraft: TemplateDraft) {
        let template = AIDraftParser.makeWorkoutTemplate(from: currentDraft)
        modelContext.insert(template)
        try? modelContext.save()
        watchSync.syncTemplates(allTemplates + [template])
        dismiss()
    }
}
