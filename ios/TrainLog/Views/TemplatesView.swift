import SwiftData
import SwiftUI

struct TemplatesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WorkoutTemplate.updatedAt, order: .reverse) private var templates: [WorkoutTemplate]
    @Query(
        filter: #Predicate<WorkoutSession> { $0.statusRaw == "inProgress" }
    ) private var inProgressSessions: [WorkoutSession]

    let onStartSession: (WorkoutSession) -> Void

    @State private var editingTemplate: WorkoutTemplate?
    @State private var templateToDelete: WorkoutTemplate?
    @State private var showConflictAlert = false
    @State private var showAITemplateGenerator = false
    @State private var showTemplateLibrary = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                if templates.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "dumbbell.fill")
                            .font(.largeTitle)
                            .foregroundStyle(AppTheme.textTertiary)
                        Text("暂无训练模板")
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("支持为每个动作分别配置热身组、正式组、递减组与力竭组。")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)

                        HStack(spacing: 12) {
                            Button("AI 生成模板") {
                                showAITemplateGenerator = true
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(AppTheme.primaryAccent)
                            .clipShape(Capsule())

                            Button("浏览模板库") {
                                showTemplateLibrary = true
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(AppTheme.elevatedSurface)
                            .clipShape(Capsule())
                        }
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(templates) { template in
                                templateRow(template)
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("训练模板")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 14) {
                        Button {
                            showTemplateLibrary = true
                        } label: {
                            Image(systemName: "books.vertical")
                                .foregroundStyle(AppTheme.warmupAmber)
                        }
                        .accessibilityLabel("浏览多场景模板库")

                        Button {
                            showAITemplateGenerator = true
                        } label: {
                            Image(systemName: "sparkles")
                                .foregroundStyle(AppTheme.workingBlue)
                        }
                        .accessibilityLabel("AI 语音或文字生成训练模板")

                        Button {
                            createNewTemplate()
                        } label: {
                            Image(systemName: "plus")
                                .foregroundStyle(AppTheme.primaryAccent)
                        }
                        .accessibilityLabel("新建训练模板")
                    }
                }
            }
            .sheet(item: $editingTemplate) { template in
                TemplateEditorView(template: template)
            }
            .sheet(isPresented: $showAITemplateGenerator) {
                AITemplateGeneratorSheet()
            }
            .sheet(isPresented: $showTemplateLibrary) {
                TemplateLibrarySheet()
            }
            .alert("确认删除模板？", isPresented: Binding(
                get: { templateToDelete != nil },
                set: { if !$0 { templateToDelete = nil } }
            )) {
                Button("删除", role: .destructive) {
                    if let target = templateToDelete {
                        modelContext.delete(target)
                        try? modelContext.save()
                    }
                    templateToDelete = nil
                }
                Button("取消", role: .cancel) {
                    templateToDelete = nil
                }
            } message: {
                Text("删除模板不会影响已保存的历史训练记录。")
            }
            .alert("已有进行中的训练", isPresented: $showConflictAlert) {
                Button("好的", role: .cancel) {}
            } message: {
                Text("请先在「训练」页继续或结束当前训练。")
            }
        }
    }

    private func templateRow(_ template: WorkoutTemplate) -> some View {
        let warmupCount = template.exercises.flatMap(\.sets).filter { $0.type == .warmup }.count
        let workingCount = template.exercises.flatMap(\.sets).filter { $0.type != .warmup }.count

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(template.name)
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    HStack(spacing: 10) {
                        Text("\(template.exercises.count) 动作")
                        Text("正式 \(workingCount) 组").foregroundStyle(AppTheme.workingBlue)
                        if warmupCount > 0 {
                            Text("热身 \(warmupCount) 组").foregroundStyle(AppTheme.warmupAmber)
                        }
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer()

                Menu {
                    Button("编辑模板") { editingTemplate = template }
                    Button("复制模板") { duplicateTemplate(template) }
                    Button("删除模板", role: .destructive) { templateToDelete = template }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            if !template.sortedExercises.isEmpty {
                Text(template.sortedExercises.map(\.name).joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
                    .lineLimit(2)
            }

            HStack(spacing: 10) {
                Button {
                    editingTemplate = template
                } label: {
                    Text("编辑")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(AppTheme.elevatedSurface)
                        .foregroundStyle(AppTheme.textPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    guard inProgressSessions.isEmpty else {
                        showConflictAlert = true
                        return
                    }
                    let session = WorkoutEngine.startSession(from: template)
                    modelContext.insert(session)
                    try? modelContext.save()
                    onStartSession(session)
                } label: {
                    Text("开始训练")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(AppTheme.primaryAccent)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .glassCard()
    }

    private func createNewTemplate() {
        let template = WorkoutTemplate(name: "新训练模板")
        let exercise = TemplateExercise(order: 0, name: "杠铃平板卧推", defaultRestSeconds: 90)
        exercise.template = template
        let warmup = TemplateSet(order: 0, type: .warmup, targetWeightKg: 20, targetReps: 12)
        warmup.exercise = exercise
        let working = TemplateSet(order: 1, type: .working, targetWeightKg: 60, targetReps: 8)
        working.exercise = exercise
        exercise.sets = [warmup, working]
        template.exercises = [exercise]

        modelContext.insert(template)
        try? modelContext.save()
        editingTemplate = template
    }

    private func duplicateTemplate(_ source: WorkoutTemplate) {
        let copy = WorkoutTemplate(name: "\(source.name) 副本", notes: source.notes)
        copy.exercises = source.sortedExercises.enumerated().map { exIndex, srcEx in
            let ex = TemplateExercise(
                order: exIndex,
                name: srcEx.name,
                defaultRestSeconds: srcEx.defaultRestSeconds,
                notes: srcEx.notes
            )
            ex.template = copy
            ex.sets = srcEx.sortedSets.enumerated().map { setIndex, srcSet in
                let set = TemplateSet(
                    order: setIndex,
                    type: srcSet.type,
                    targetWeightKg: srcSet.targetWeightKg,
                    targetReps: srcSet.targetReps
                )
                set.exercise = ex
                return set
            }
            return ex
        }
        modelContext.insert(copy)
        try? modelContext.save()
    }
}
