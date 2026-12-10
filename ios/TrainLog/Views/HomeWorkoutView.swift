import SwiftData
import SwiftUI

struct HomeWorkoutView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var healthKit: HealthKitService
    @EnvironmentObject private var watchSync: WatchSyncManager

    @Query(sort: \WorkoutTemplate.updatedAt, order: .reverse) private var templates: [WorkoutTemplate]
    @Query(
        filter: #Predicate<WorkoutSession> { $0.statusRaw == "inProgress" },
        sort: \WorkoutSession.startedAt,
        order: .reverse
    ) private var inProgressSessions: [WorkoutSession]
    @Query(
        filter: #Predicate<WorkoutSession> { $0.statusRaw == "completed" },
        sort: \WorkoutSession.startedAt,
        order: .reverse
    ) private var completedSessions: [WorkoutSession]
    @Query(sort: \MealEntry.loggedAt, order: .reverse) private var allMeals: [MealEntry]

    let onOpenSession: (WorkoutSession) -> Void
    let onSwitchToTemplates: () -> Void
    let onSwitchToDiet: () -> Void
    let onSwitchToHistory: () -> Void

    @State private var profile = BodyProfile.load()
    @State private var showAudioSettings = false
    @State private var showAISettings = false
    @State private var showAIWorkoutLog = false
    @State private var showAssessmentDetail = false
    @State private var showTemplateLibrary = false
    @State private var showConflictAlert = false

    private var activeInProgressSession: WorkoutSession? {
        inProgressSessions.first
    }

    private var todaySessions: [WorkoutSession] {
        completedSessions.filter { Calendar.current.isDateInToday($0.startedAt) }
    }

    private var weeklyWorkoutCount: Int {
        guard let weekAgo = Calendar.current.date(byAdding: .day, value: -6, to: Calendar.current.startOfDay(for: Date())) else {
            return 0
        }
        return completedSessions.filter { $0.startedAt >= weekAgo }.count
    }

    private var todayVolumeKg: Double {
        todaySessions.reduce(0) { $0 + WorkoutEngine.calculateStats(for: $1).workingVolumeKg }
    }

    private var todayBudget: DailyCalorieBudget {
        let estimatedBurn = NutritionCalculator.estimateWorkoutBurnKcal(sessions: todaySessions, bodyWeightKg: profile.weightKg)
        let effectiveBurn = HealthKitService.effectiveWorkoutBurnKcal(
            healthKitActiveBurn: healthKit.todayActiveBurnKcal,
            estimatedSessionBurn: estimatedBurn
        ).kcal
        let consumed = allMeals
            .filter { Calendar.current.isDateInToday($0.loggedAt) }
            .reduce(0) { $0 + $1.totalKcal }

        return NutritionCalculator.calculateDailyBudget(
            profile: profile,
            todayWorkoutBurnKcal: effectiveBurn,
            todayConsumedKcal: consumed
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        if let current = activeInProgressSession {
                            inProgressBanner(current)
                        }

                        overviewBentoGrid

                        assessmentBannerCard

                        quickActionsBentoGrid

                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("从模板开练")
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                                Button("管理模板") {
                                    onSwitchToTemplates()
                                }
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.workingBlue)
                            }

                            if templates.isEmpty {
                                emptyTemplatesCard
                            } else {
                                ForEach(templates) { template in
                                    templateQuickCard(template)
                                }
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("训练随手记")
            .onAppear {
                profile = BodyProfile.load()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 14) {
                        Button {
                            showAISettings = true
                        } label: {
                            Image(systemName: "sparkles")
                                .foregroundStyle(AppTheme.workingBlue)
                        }
                        .accessibilityLabel("AI 引擎设置")

                        Button {
                            showAudioSettings = true
                        } label: {
                            Image(systemName: "airpodspro")
                                .foregroundStyle(AppTheme.primaryAccent)
                        }
                        .accessibilityLabel("AirPods 播报设置")
                    }
                }
            }
            .sheet(isPresented: $showAudioSettings) {
                AudioSettingsSheet()
            }
            .sheet(isPresented: $showAISettings) {
                AISettingsSheet()
            }
            .sheet(isPresented: $showAIWorkoutLog) {
                AIWorkoutLogSheet()
            }
            .sheet(isPresented: $showAssessmentDetail) {
                AssessmentDetailSheet(
                    assessment: todayAssessment,
                    budget: todayBudget,
                    profile: profile
                )
            }
            .sheet(isPresented: $showTemplateLibrary) {
                TemplateLibrarySheet()
            }
            .alert("已有进行中的训练", isPresented: $showConflictAlert) {
                Button("继续当前训练") {
                    if let current = activeInProgressSession {
                        onOpenSession(current)
                    }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("当前一次训练尚未结束，请先继续或结束当前训练，再开启新的训练。")
            }
        }
    }

    private var overviewBentoGrid: some View {
        HStack(spacing: 12) {
            Button(action: onSwitchToDiet) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "flame.fill")
                            .foregroundStyle(todayBudget.isOverBudget ? AppTheme.failureRed : AppTheme.primaryAccent)
                        Text("今日热量")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                        Spacer()
                        Text(profile.dietGoal.displayName)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(AppTheme.workingBlue)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(AppTheme.workingBlue.opacity(0.14))
                            .clipShape(Capsule())
                    }

                    Text("\(Int(abs(todayBudget.remainingKcal)))")
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(todayBudget.isOverBudget ? AppTheme.failureRed : AppTheme.textPrimary)

                    Text(todayBudget.isOverBudget ? "已超标 kcal · 上限 \(Int(todayBudget.recommendedMaxKcal))" : "还可摄入 kcal · 上限 \(Int(todayBudget.recommendedMaxKcal))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(AppTheme.textTertiary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(padding: 14)
            }
            .buttonStyle(.plain)

            Button(action: onSwitchToHistory) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "figure.strengthtraining.traditional")
                            .foregroundStyle(AppTheme.workingBlue)
                        Text("本周训练")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                        Spacer()
                        if watchSync.isPaired {
                            Image(systemName: "applewatch")
                                .font(.caption2)
                                .foregroundStyle(watchSync.isReachable ? AppTheme.primaryAccent : AppTheme.textTertiary)
                        }
                    }

                    Text("\(weeklyWorkoutCount) 次")
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(AppTheme.textPrimary)

                    Text(todayVolumeKg > 0 ? "今日正式容量 \(Formatters.volume(todayVolumeKg))" : "今日尚未记录正式组")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(AppTheme.textTertiary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(padding: 14)
            }
            .buttonStyle(.plain)
        }
    }

    private var todayAssessment: PersonalAssessment {
        PersonalAssessmentEngine.evaluate(
            health: healthKit.snapshot,
            weeklyWorkoutCount: weeklyWorkoutCount,
            budget: todayBudget,
            profile: profile
        )
    }

    private var assessmentBannerCard: some View {
        let assessment = todayAssessment
        return Button {
            showAssessmentDetail = true
        } label: {
            HStack(spacing: 12) {
                VStack(spacing: 2) {
                    Text("\(assessment.score)")
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(assessment.level == .fatigued ? AppTheme.warmupAmber : AppTheme.primaryAccent)
                    Text(assessment.level.rawValue)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .frame(width: 62)

                VStack(alignment: .leading, spacing: 4) {
                    Text("今日个性化评估")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(assessment.headline)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(2)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .glassCard(padding: 14)
        }
        .buttonStyle(.plain)
    }

    private var quickActionsBentoGrid: some View {
        HStack(spacing: 12) {
            Button {
                if activeInProgressSession != nil {
                    showConflictAlert = true
                    return
                }
                let session = WorkoutEngine.createBlankSession()
                modelContext.insert(session)
                try? modelContext.save()
                onOpenSession(session)
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(AppTheme.primaryAccent)
                    Text("空白自由开练")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("边练边加动作与热身组")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(padding: 14)
            }
            .buttonStyle(.plain)

            Button {
                showAIWorkoutLog = true
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.title2)
                        .foregroundStyle(AppTheme.workingBlue)
                    Text("AI 随手记训练")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("语音听写自动拆热身/正式组")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(padding: 14)
            }
            .buttonStyle(.plain)
        }
    }

    private func inProgressBanner(_ session: WorkoutSession) -> some View {
        let stats = WorkoutEngine.calculateStats(for: session)
        return Button {
            onOpenSession(session)
        } label: {
            HStack(spacing: 12) {
                Circle()
                    .fill(AppTheme.primaryAccent)
                    .frame(width: 10, height: 10)

                VStack(alignment: .leading, spacing: 4) {
                    Text("训练进行中 · \(session.title)")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("已完成 \(stats.completedWorkingSets) 正式组 · \(stats.completedWarmupSets) 热身组")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer()

                Text("继续")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(AppTheme.primaryAccent)
                    .clipShape(Capsule())
            }
            .glassCard()
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                    .stroke(AppTheme.primaryAccent.opacity(0.45), lineWidth: 1.2)
            )
        }
        .buttonStyle(.plain)
    }

    private var emptyTemplatesCard: some View {
        VStack(spacing: 12) {
            Text("还没有训练模板")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)
            Text("你可以载入包含热身组与正式组的示例模板，或去模板页用 AI 语音生成。")
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                Button("挑选场景模板库") {
                    showTemplateLibrary = true
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(AppTheme.primaryAccent)
                .clipShape(Capsule())

                Button("去模板页") {
                    onSwitchToTemplates()
                }
                .font(.subheadline.weight(.semibold))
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

    private func templateQuickCard(_ template: WorkoutTemplate) -> some View {
        let warmupCount = template.exercises.flatMap(\.sets).filter { $0.type == .warmup }.count
        let workingCount = template.exercises.flatMap(\.sets).filter { $0.type != .warmup }.count

        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(template.name)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                HStack(spacing: 10) {
                    Text("\(template.exercises.count) 动作")
                    Text("正式 \(workingCount) 组")
                        .foregroundStyle(AppTheme.workingBlue)
                    if warmupCount > 0 {
                        Text("热身 \(warmupCount) 组")
                            .foregroundStyle(AppTheme.warmupAmber)
                    }
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer()

            Button {
                if activeInProgressSession != nil {
                    showConflictAlert = true
                    return
                }
                let session = WorkoutEngine.startSession(from: template)
                modelContext.insert(session)
                try? modelContext.save()
                onOpenSession(session)
            } label: {
                Text("开练")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(AppTheme.primaryAccent)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .glassCard()
    }
}
