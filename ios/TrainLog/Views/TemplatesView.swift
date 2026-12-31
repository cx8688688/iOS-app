import SwiftData
import SwiftUI

struct TemplatesView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.recordDay) private var recordDay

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
    @State private var creatingTemplate = false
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

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background

                ScrollView {
                    VStack(spacing: 14) {
                        weeklyBannerCard
                            .staggeredEntrance(0)
                        if let plan = currentPlan {
                            planDetails(plan)
                                .staggeredEntrance(1)
                        }

                        if templates.isEmpty {
                            emptyTemplatesCard
                                .staggeredEntrance(1)
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                                ForEach(templates) { template in
                                    editorialTemplateCard(template)
                                }
                            }
                            .staggeredEntrance(1)
                        }

                        scienceEvidenceSection
                            .staggeredEntrance(2)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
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
                            Button { creatingTemplate = true } label: {
                                Label("新建空白模板", systemImage: "square.and.pencil")
                            }
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .frame(width: 34, height: 34)
                            .background(AppTheme.sunshineYellow)
                            .clipShape(Circle())
                            .shadow(color: AppTheme.sunshineYellow.opacity(0.32), radius: 6, x: 0, y: 2)
                    }
                    .accessibilityLabel("添加计划或模板")
                    .accessibilityIdentifier("plan.add")
                }
            }
            .sheet(isPresented: $creatingTemplate) { TemplateEditorView() }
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
        let today = Weekday.from(date: recordDay)
        let weekSummary = MuscleRecoveryEngine.summarizeCurrentWeek(sessions: completedSessions)

        return VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("本周")
                        .font(.system(size: 18, weight: .black))
                        .foregroundStyle(AppTheme.textPrimary)
                    if let plan = currentPlan {
                        Text(plan.name)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AppTheme.textPrimary.opacity(0.68))
                    }
                }
                Spacer()
                Button {
                    showAIWeeklyPlan = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 11, weight: .bold))
                        Text(currentPlan == nil ? "AI 排一周" : "重排")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6.5)
                    .background(Color.white.opacity(0.46))
                    .overlay(
                        Capsule()
                            .stroke(Color.white.opacity(0.65), lineWidth: 0.75)
                    )
                    .clipShape(Capsule())
                }
                .buttonStyle(LiquidPressButtonStyle())
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(AppTheme.sunshineYellow)

            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    ForEach(Weekday.allCases) { day in
                        let doneTitle = weekSummary.completedWeekdays[day]
                        let plannedItem = currentPlan?.item(for: day)
                        let isToday = day == today
                        let linked = templates.first { $0.id == plannedItem?.templateId }

                        Button {
                            if let linked { startWorkout(from: linked) }
                        } label: {
                            VStack(spacing: 6) {
                                Text(day.shortLabel)
                                    .font(.system(size: 10.5, weight: isToday ? .bold : .medium))
                                    .foregroundStyle(isToday ? AppTheme.textPrimary : AppTheme.textTertiary)

                                ZStack {
                                    if doneTitle != nil {
                                        Circle()
                                            .fill(Color.white)
                                            .frame(width: 34, height: 34)
                                            .overlay(
                                                Circle()
                                                    .stroke(completedRingColor(for: day), lineWidth: 2.2)
                                            )
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(AppTheme.textPrimary)
                                    } else if isToday {
                                        Circle()
                                            .stroke(AppTheme.textPrimary.opacity(0.55), lineWidth: 1.5)
                                            .frame(width: 36, height: 36)
                                        Circle()
                                            .fill(Color.white)
                                            .frame(width: 30, height: 30)
                                            .overlay(
                                                Circle()
                                                    .stroke(Color.black.opacity(0.14), lineWidth: 0.8)
                                            )
                                        Text(dayNumberText(for: day))
                                            .font(.system(size: 13, weight: .heavy).monospacedDigit())
                                            .foregroundStyle(AppTheme.textPrimary)
                                    } else {
                                        Circle()
                                            .fill(Color.white.opacity(0.85))
                                            .frame(width: 32, height: 32)
                                            .overlay(
                                                Circle()
                                                    .stroke(Color.black.opacity(0.10), lineWidth: 1)
                                            )
                                        Text(dayNumberText(for: day))
                                            .font(.system(size: 12.5, weight: .medium).monospacedDigit())
                                            .foregroundStyle(AppTheme.textPrimary.opacity(0.75))
                                    }
                                }
                                .frame(height: 36)

                                Text(doneTitle ?? linked?.name ?? (plannedItem?.isRestDay == true ? "休息" : ""))
                                    .font(.system(size: 9.5, weight: .medium))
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
                .padding(.horizontal, 8)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(red: 0.963, green: 0.966, blue: 0.974))
                )
            }
            .padding(10)
            .background(AppTheme.cardSurface)
        }
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                .stroke(Color.black.opacity(0.045), lineWidth: 0.75)
        )
        .shadow(color: Color.black.opacity(0.044), radius: 16, x: 0, y: 6)
        .shadow(color: Color.black.opacity(0.018), radius: 3, x: 0, y: 1)
    }

    private func completedRingColor(for day: Weekday) -> LinearGradient {
        switch day.rawValue % 3 {
        case 1:
            return LinearGradient(
                colors: [Color(red: 0.64, green: 0.45, blue: 0.96), Color(red: 0.48, green: 0.34, blue: 0.88)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case 2:
            return LinearGradient(
                colors: [Color(red: 0.92, green: 0.48, blue: 0.74), Color(red: 0.82, green: 0.36, blue: 0.64)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        default:
            return LinearGradient(
                colors: [Color(red: 0.36, green: 0.68, blue: 0.98), Color(red: 0.24, green: 0.54, blue: 0.92)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
    }

    private func editorialTemplateCard(_ template: WorkoutTemplate) -> some View {
        let warmupCount = template.exercises.flatMap(\.sets).filter { $0.type == .warmup }.count
        let workingCount = template.exercises.flatMap(\.sets).filter { $0.type != .warmup }.count
        let group = MuscleRecoveryEngine.primaryGroup(for: template.name, exercises: template.sortedExercises.map(\.name))

        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer()
                Text("\(template.exercises.count) 动作")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(AppTheme.elevatedSurface)
                    .clipShape(Capsule())
            }

            Spacer(minLength: 6)

            Text(group.editorialBanner)
                .font(AppTheme.editorialHeadline(size: 38))
                .lineSpacing(-5)
                .tracking(-0.5)
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color(red: 0.54, green: 0.57, blue: 0.63),
                            Color(red: 0.11, green: 0.12, blue: 0.15),
                            Color(red: 0.42, green: 0.45, blue: 0.51),
                            Color(red: 0.08, green: 0.09, blue: 0.11)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(color: Color.black.opacity(0.08), radius: 4, x: 0, y: 3)
                .lineLimit(2)
                .minimumScaleFactor(0.65)
                .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)

            Spacer(minLength: 8)

            VStack(alignment: .leading, spacing: 2) {
                Text(template.name)
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                Text("正式 \(workingCount) · 热身 \(warmupCount)")
                    .font(.system(size: 10.5).monospacedDigit())
                    .foregroundStyle(AppTheme.textSecondary)
            }

            HStack(spacing: 6) {
                Button {
                    startWorkout(from: template)
                } label: {
                    Text("开练")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(AppTheme.sunshineYellow)
                        .clipShape(Capsule())
                }
                .buttonStyle(LiquidPressButtonStyle())

                Menu {
                    Button("编辑模板") { editingTemplate = template }
                    Button("复制模板") { duplicateTemplate(template) }
                    Button("删除模板", role: .destructive) { templateToDelete = template }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(width: 31, height: 31)
                        .background(AppTheme.elevatedSurface)
                        .clipShape(Circle())
                }
            }
            .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, minHeight: 196, alignment: .leading)
        .glassCard(padding: 14)
    }

    private var scienceEvidenceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("训练与饮食参考")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(ScienceEvidenceLibrary.all.enumerated()), id: \.element.id) { idx, topic in
                    Button {
                        selectedEvidenceTopic = topic
                    } label: {
                        HStack(spacing: 10) {
                            Text(topic.category.rawValue)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(AppTheme.elevatedSurface)
                                .clipShape(Capsule())

                            Text(topic.title)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)

                            Spacer()

                            Text("\(topic.references.count) 篇文献")
                                .font(.system(size: 11))
                                .foregroundStyle(AppTheme.textTertiary)

                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(AppTheme.textTertiary)
                        }
                        .padding(.vertical, 13)
                        .padding(.horizontal, 12)
                    }
                    .buttonStyle(.plain)

                    if idx < ScienceEvidenceLibrary.all.count - 1 {
                        Divider()
                            .opacity(0.45)
                            .padding(.leading, 12)
                    }
                }
            }
            .glassCard(padding: 4)
        }
        .padding(.top, 2)
    }

    private var emptyTemplatesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("点右上「+」添加计划")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            VStack(spacing: 10) {
                HStack {
                    HStack(spacing: 5) {
                        Capsule().fill(Color.black.opacity(0.10)).frame(width: 28, height: 10)
                        Capsule().fill(Color.black.opacity(0.05)).frame(width: 22, height: 10)
                        Capsule().fill(Color.black.opacity(0.05)).frame(width: 22, height: 10)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Color.white)
                    .clipShape(Capsule())
                    Spacer()
                    ZStack {
                        Circle()
                            .fill(AppTheme.sunshineYellow.opacity(0.28))
                            .frame(width: 28, height: 28)
                        Circle()
                            .fill(AppTheme.sunshineYellow)
                            .frame(width: 20, height: 20)
                        Image(systemName: "plus")
                            .font(.system(size: 9, weight: .black))
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                }

                VStack(spacing: 0) {
                    Rectangle()
                        .fill(AppTheme.sunshineYellow)
                        .frame(height: 10)
                    HStack(spacing: 10) {
                        ForEach(0..<7, id: \.self) { idx in
                            Circle()
                                .fill(idx == 3 ? AppTheme.textPrimary : Color.black.opacity(0.10))
                                .frame(width: 10, height: 10)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.white)
                }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                HStack(spacing: 8) {
                    ForEach(0..<2, id: \.self) { _ in
                        VStack(alignment: .leading, spacing: 5) {
                            Capsule().fill(Color.black.opacity(0.42)).frame(width: 46, height: 5)
                            Capsule().fill(Color.black.opacity(0.12)).frame(width: 68, height: 4)
                            Spacer(minLength: 10)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(red: 0.96, green: 0.963, blue: 0.972))
            )

            Text("让 AI 排一周、语音做模板、拍图导入，或直接挑内置模板库，都在右上角菜单里。")
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.textSecondary)

            HStack(spacing: 10) {
                Button {
                    showAIWeeklyPlan = true
                } label: {
                    Text("AI 排一周")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(AppTheme.sunshineYellow)
                        .clipShape(Capsule())
                }
                .buttonStyle(LiquidPressButtonStyle())

                Button {
                    showTemplateLibrary = true
                } label: {
                    Text("8 套场景模板库")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(AppTheme.cardSurface)
                        .overlay(Capsule().stroke(Color.black.opacity(0.06), lineWidth: 0.75))
                        .clipShape(Capsule())
                }
                .buttonStyle(LiquidPressButtonStyle())
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                .fill(Color(red: 0.922, green: 0.927, blue: 0.938))
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                        .stroke(Color.white.opacity(0.75), lineWidth: 0.75)
                )
        )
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
        let now = recordDay
        let today = Weekday.from(date: now)
        let offset = weekday.rawValue - today.rawValue
        let targetDate = Calendar.current.date(byAdding: .day, value: offset, to: now) ?? now
        return "\(Calendar.current.component(.day, from: targetDate))"
    }

    private func duplicateTemplate(_ source: WorkoutTemplate) {
        var draft = TemplateDraft(editing: source)
        draft.name += " 副本"
        do {
            try RecordStore.saveTemplate(draft, in: modelContext)
        } catch { saveError = error.localizedDescription }
    }
}
