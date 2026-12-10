import SwiftData
import SwiftUI

struct TemplateLibrarySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var selectedScene: TemplateScene = .gym
    @State private var importedIDs: Set<String> = []

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 14) {
                        Picker("训练场景", selection: $selectedScene) {
                            ForEach(TemplateScene.allCases) { scene in
                                Text(scene.displayName).tag(scene)
                            }
                        }
                        .pickerStyle(.segmented)
                        .glassCard(padding: 10)

                        ForEach(TemplateLibrary.templates(for: selectedScene)) { spec in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(spacing: 6) {
                                        Text(spec.name)
                                            .font(.headline)
                                            .foregroundStyle(AppTheme.textPrimary)
                                        Text(spec.focusTag)
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(AppTheme.workingBlue)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(AppTheme.workingBlue.opacity(0.14))
                                            .clipShape(Capsule())
                                    }
                                    Text(spec.summary)
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.textSecondary)
                                }

                                Spacer()

                                let alreadyImported = importedIDs.contains(spec.id)
                                Button {
                                    let built = spec.builder()
                                    modelContext.insert(built)
                                    try? modelContext.save()
                                    importedIDs.insert(spec.id)
                                } label: {
                                    Text(alreadyImported ? "已添加" : "导入")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(alreadyImported ? AppTheme.primaryAccent : .white)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(alreadyImported ? AppTheme.primaryAccent.opacity(0.16) : AppTheme.primaryAccent)
                                        .clipShape(Capsule())
                                }
                                .disabled(alreadyImported)
                                .buttonStyle(.plain)
                            }
                            .glassCard()
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("场景化模板库")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundStyle(AppTheme.primaryAccent)
                }
            }
        }
    }
}
