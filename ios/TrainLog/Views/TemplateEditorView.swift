import SwiftData
import SwiftUI

struct TemplateEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    private let template: WorkoutTemplate?
    private let original: TemplateDraft
    @State private var draft: TemplateDraft
    @State private var discardChanges = false
    @State private var saveError: String?
    @State private var didSave = false

    init(template: WorkoutTemplate? = nil) {
        self.template = template
        let copy = TemplateDraft(editing: template)
        original = copy
        _draft = State(initialValue: copy)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        TextField("模板名称", text: $draft.name)
                            .font(.headline)
                            .textFieldStyle(.roundedBorder)
                        TextField("备注（可选）", text: $draft.notes, axis: .vertical)
                            .lineLimit(1...5)
                            .textFieldStyle(.roundedBorder)
                        if draft.exercises.isEmpty {
                            Text("添加一个动作，再设置热身组、正式组和休息时间。")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        TemplateDraftEditor(draft: $draft, showName: false)
                    }
                    .glassCard()
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(template == nil ? "新建模板" : "编辑模板")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        if draft == original { dismiss() }
                        else { discardChanges = true }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(didSave || draft == original)
                }
            }
            .interactiveDismissDisabled(draft != original)
            .alert("放弃本次修改？", isPresented: $discardChanges) {
                Button("放弃修改", role: .destructive) { dismiss() }
                Button("继续编辑", role: .cancel) {}
            }
            .alert("未能保存模板", isPresented: Binding(
                get: { saveError != nil }, set: { if !$0 { saveError = nil } }
            )) { Button("好", role: .cancel) {} } message: { Text(saveError ?? "") }
        }
    }

    private func save() {
        guard !didSave else { return }
        do {
            try RecordStore.saveTemplate(draft, replacing: template, in: modelContext)
            didSave = true
            dismiss()
        } catch {
            saveError = "草稿仍在，可以重试。\(error.localizedDescription)"
        }
    }
}
