import SwiftData
import SwiftUI

struct TemplatesView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \WorkoutTemplate.updatedAt, order: .reverse) private var templates: [WorkoutTemplate]
    @Query(sort: \WeeklyPlan.updatedAt, order: .reverse) private var weeklyPlans: [WeeklyPlan]
    @Query(
        filter: #Predicate<WorkoutSession> { $0.statusRaw == "inProgress" }
    ) private var inProgressSessions: [WorkoutSession]
    @Query(
        filter: #Predicate<WorkoutSession> { $0.statusRaw == "completed" },
        sort: \WorkoutSession.startedAt,
        order: .reverse
    ) private var completedSessions: [WorkoutSession]

    let onStartSession: (WorkoutSession) -> Void

    @State private var saveError: String?
    @State private var editingTemplate: WorkoutTemplate?
    @State private var templateToDelete: WorkoutTemplate?
    @State private var showConflictAlert = false
    @State private var showAITemplateGenerator = false
    @State private var showAIWeeklyPlan = false
    @State private var showImageImport = false
    @State private var showTemplateLibrary = false
    @State private var showWeightLossSheet = false
    @State private var selectedEvidenceTopic: ScienceEvidenceTopic?

    private var currentPlan: WeeklyPlan? {
        weeklyPlans.first
    }

    private var weekSummary: WeeklyTrainingSummary {
        MuscleRecoveryEngine.summarizeCurrentWeek(sessions: completedSessions)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background

                ScrollView {
                    VStack(spacing: 16) {
                        weeklyBannerCard
                        if let plan = currentPlan {
                            planDetails(plan)
                        }

                        if templates.isEmpty {
                            emptyTemplatesCard
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                                ForEach(templates) { template in
                                    editorialTemplateCard(template)
                                }
                            }
                        }

                        scienceEvidenceSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle("计划")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Section("排一周") {
                            Button { showAIWeeklyPlan = true } label: {
                                Label("让 AI 帮我排一周训练", systemImage: "sparkles")
                            }
                            Button { showWeightLossSheet = true } label: {
                                Label("减肥专属训练 + 饮食方案", systemImage: "flame")
                            }
                        }
                        Section("训练模板") {
                            Button { showAITemplateGenerator = true } label: {
                                Label("语音 / 文字让 AI 做模板", systemImage: "mic")
                            }
                            Button { showImageImport = true } label: {
                                Label("图片 / 手写计划导入", systemImage: "viewfinder")
                            }
                            Button { showTemplateLibrary = true } label: {
                                Label("浏览 8 套场景模板库", systemImage: "books.vertical")
                            }
                            Button { createNewTemplate() } label: {
                                Label("新建空白模板", systemImage: "square.and.pencil")
                            }
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .frame(width: 34, height: 34)
                            .background(AppTheme.sunshineYellow)
                            .clipShape(Circle())
                    }
                    .accessibilityLabel("添加计划或模板")
                }
            }
            .sheet(item: $editingTemplate) { template in
                TemplateEditorView(template: template)
            }
            .sheet(isPresented: $showAITemplateGenerator) {
                AITemplateGeneratorSheet()
            }
            .sheet(isPresented: $showAIWeeklyPlan) {
                AIWeeklyPlanSheet()
            }
            .sheet(isPresented: $showImageImport) {
                AIImagePlanImportSheet()
            }
            .sheet(isPresented: $showTemplateLibrary) {
                TemplateLibrarySheet()
            }
            .sheet(isPresented: $showWeightLossSheet) {
                WeightLossPlanSheet()
            }
            .sheet(item: $selectedEvidenceTopic) { topic in
                ScienceEvidenceSheet(initialTopic: topic)
            }
            .alert("确认删除模板？", isPresented: Binding(
                get: { templateToDelete != nil },
                set: { if !$0 { templateToDelete = nil } }
            )) {
                Button("删除", role: .destructive) {
                    if let target = templateToDelete {
                        do {
                            try RecordStore.commit(in: modelContext) {
                                for plan in weeklyPlans {
                                    for day in plan.days where day.templateId == target.id {
                                        day.templateId = nil
                                        day.label = "模板已删除"
                                    }
                                }
                                modelContext.delete(target)
                            }
                        } catch { saveError = error.localizedDescription }
                    }
                    templateToDelete = nil
                }
                Button("取消", role: .cancel) {
                    templateToDelete = nil
                }
            } message: {
                Text("若周计划使用了该模板，将同时取消关联。已保存的训练历史会保留。")
            }
            .alert("未能保存更改", isPresented: Binding(
                get: { saveError != nil }, set: { if !$0 { saveError = nil } }
            )) { Button("好", role: .cancel) {} } message: { Text(saveError ?? "") }
            .alert("已有进行中的训练", isPresented: $showConflictAlert) {
                Button("好的", role: .cancel) {}
            } message: {
                Text("请先在「主页」继续或结束当前训练。")
            }
        }
    }

    private func planDetails(_ plan: WeeklyPlan) -> some View {
        DisclosureGroup("查看本周安排和建议") {
            VStack(alignment: .leading, spacing: 10) {
                if !plan.goalSummary.isEmpty { Text(verbatim: plan.goalSummary) }
                ForEach(plan.sortedDays) { day in
                    HStack {
                        Text(day.weekday.fullLabel).bold()
                        if let template = templates.first(where: { $0.id == day.templateId }) {
                            Text(verbatim: template.name)
                            Spacer()
                            Button("查看") { editingTemplate = template }
                                .accessibilityLabel("查看\(day.weekday.fullLabel)模板")
                            Button("开练") { startWorkout(from: template) }
                                .accessibilityLabel("开始\(day.weekday.fullLabel)训练")
                        } else {
                            Text(day.isRestDay ? "休息" : "模板已删除")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(minHeight: 40)
                }
                if let advice = plan.dietAdvice, !advice.isEmpty {
                    Text("饮食建议").font(.headline)
                    Text(verbatim: advice)
                }
                if let source = plan.sourceText, !source.isEmpty {
                    DisclosureGroup("生成时的要求") {
                        Text(verbatim: source).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .font(.subheadline)
            .padding(.top, 8)
        }
        .glassCard()
    }

    private var weeklyBannerCard: some View {
        let today = Weekday.from(date: Date())

        return VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("本周")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    if let plan = currentPlan {
                        Text(plan.name)
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textPrimary.opacity(0.72))
                    }
                }
                Spacer()
                Button {
                    showAIWeeklyPlan = true
                } label: {
                    Label(currentPlan == nil ? "AI 排一周" : "重排周计划", systemImage: "sparkles")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.65))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(AppTheme.sunshineYellow)

            HStack(spacing: 4) {
                ForEach(Weekday.allCases) { day in
                    let doneTitle = weekSummary.completedWeekdays[day]
                    let plannedItem = currentPlan?.item(for: day)
                    let isToday = day == today
                    let linked = templates.first { $0.id == plannedItem?.templateId }

                    Button {
                        if let linked { startWorkout(from: linked) }
                    } label: {
                        VStack(spacing: 5) {
                            Text(day.shortLabel)
                                .font(.caption2)
                                .foregroundStyle(AppTheme.textSecondary)

                            ZStack {
                                Circle()
                                    .stroke(
                                        doneTitle != nil ? AppTheme.dropsetPurple : (isToday ? AppTheme.textPrimary : AppTheme.elevatedSurface),
                                        lineWidth: doneTitle != nil || isToday ? 2 : 1.5
                                    )
                                    .frame(width: 34, height: 34)

                                if doneTitle != nil {
                                    Image(systemName: "checkmark")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                } else {
                                    Text(dayNumberText(for: day))
                                        .font(.caption.weight(isToday ? .bold : .medium).monospacedDigit())
                                        .foregroundStyle(AppTheme.textPrimary)
                                }
                            }

                            Text(doneTitle ?? linked?.name ?? (plannedItem?.isRestDay == true ? "休息" : ""))
                                .font(.system(size: 9))
                                .foregroundStyle(AppTheme.textSecondary)
                                .lineLimit(1)
                                .frame(height: 12)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .disabled(linked == nil)
                    .accessibilityLabel("\(day.fullLabel)，\(doneTitle ?? linked?.name ?? "无训练模板")")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 12)
            .background(Color.white)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: Color.black.opacity(0.05), radius: 12, x: 0, y: 5)
    }

    private func editorialTemplateCard(_ template: WorkoutTemplate) -> some View {
        let warmupCount = template.exercises.flatMap(\.sets).filter { $0.type == .warmup }.count
        let workingCount = template.exercises.flatMap(\.sets).filter { $0.type != .warmup }.count
        let group = MuscleRecoveryEngine.primaryGroup(for: template.name, exercises: template.sortedExercises.map(\.name))

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Spacer()
                Text("\(template.exercises.count) 动作")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(AppTheme.elevatedSurface)
                    .clipShape(Capsule())
            }

            Text(group.editorialBanner)
                .font(.system(size: 24, weight: .black, design: .rounded))
                .foregroundStyle(
                    LinearGradient(
                        colors: [AppTheme.textPrimary, AppTheme.textPrimary.opacity(0.45)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .lineLimit(2)
                .minimumScaleFactor(0.75)
                .frame(minHeight: 54, alignment: .leading)

            VStack(alignment: .leading, spacing: 3) {
                Text(template.name)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                Text("正式 \(workingCount) · 热身 \(warmupCount)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(AppTheme.textSecondary)
            }

            HStack(spacing: 6) {
                Button {
                    startWorkout(from: template)
                } label: {
                    Text("开练")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(AppTheme.sunshineYellow)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Menu {
                    Button("编辑模板") { editingTemplate = template }
                    Button("复制模板") { duplicateTemplate(template) }
                    Button("删除模板", role: .destructive) { templateToDelete = template }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(width: 30, height: 30)
                        .background(AppTheme.elevatedSurface)
                        .clipShape(Circle())
                }
            }
        }
        .glassCard(padding: 14)
    }

    private var scienceEvidenceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("科学依据 · 练吃百科")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

            VStack(spacing: 0) {
                ForEach(Array(ScienceEvidenceLibrary.all.enumerated()), id: \.element.id) { idx, topic in
                    Button {
                        selectedEvidenceTopic = topic
                    } label: {
                        HStack(spacing: 10) {
                            Text(topic.category.rawValue)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(AppTheme.sunshineYellow.opacity(0.42))
                                .clipShape(Capsule())

                            Text(topic.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)

                            Spacer()

                            Text("\(topic.references.count) 篇依据")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.textSecondary)

                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.textTertiary)
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 12)
                    }
                    .buttonStyle(.plain)

                    if idx < ScienceEvidenceLibrary.all.count - 1 {
                        Divider().padding(.leading, 12)
                    }
                }
            }
            .glassCard(padding: 4)
        }
        .padding(.top, 4)
    }

    private var emptyTemplatesCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "sparkles.rectangle.stack")
                .font(.largeTitle)
                .foregroundStyle(AppTheme.sunshineYellow)
            Text("还没有训练模板")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text("点右上角黄色「+」让 AI 排一周计划、语音生成模板、拍图导入，或直接挑内置模板库。")
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 10) {
                Button("AI 排一周") { showAIWeeklyPlan = true }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(AppTheme.sunshineYellow)
                    .clipShape(Capsule())

                Button("8 套场景模板库") { showTemplateLibrary = true }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(AppTheme.elevatedSurface)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity)
        .glassCard()
    }

    private func startWorkout(from template: WorkoutTemplate) {
        guard inProgressSessions.isEmpty else {
            showConflictAlert = true
            return
        }
        let session = WorkoutEngine.startSession(from: template)
        do {
            try RecordStore.commit(in: modelContext) { modelContext.insert(session) }
            onStartSession(session)
        } catch { saveError = error.localizedDescription }
    }

    private func dayNumberText(for weekday: Weekday) -> String {
        let now = Date()
        let today = Weekday.from(date: now)
        let offset = weekday.rawValue - today.rawValue
        let targetDate = Calendar.current.date(byAdding: .day, value: offset, to: now) ?? now
        return "\(Calendar.current.component(.day, from: targetDate))"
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
        do {
            try RecordStore.commit(in: modelContext) { modelContext.insert(copy) }
        } catch { saveError = error.localizedDescription }
    }
}
