import SwiftData
import SwiftUI

struct HomeWorkoutView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.recordDay) private var recordDay
    @EnvironmentObject private var healthKit: HealthKitService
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
    let onSwitchToPlan: () -> Void

    @State private var profile = BodyProfile.load()
    @State private var showMealCapture = false
    @State private var showAudioSettings = false
    @State private var showAISettings = false
    @State private var showAIWorkoutLog = false
    @State private var showAssessmentDetail = false
    @State private var showWeightLossSheet = false
    @State private var showConflictAlert = false
    @State private var saveError: String?

    private var activeInProgressSession: WorkoutSession? {
        inProgressSessions.first
    }

    private var weekSummary: WeeklyTrainingSummary {
        MuscleRecoveryEngine.summarizeCurrentWeek(sessions: completedSessions)
    }

    private var recoveryStatuses: [MuscleRecoveryStatus] {
        MuscleRecoveryEngine.evaluateRecovery(sessions: completedSessions)
    }

    private var todayBudget: DailyCalorieBudget {
        NutritionCalculator.budget(
            on: recordDay, profile: profile, sessions: completedSessions, meals: allMeals,
            healthKitActiveBurn: healthKit.todayActiveBurnKcal
        )
    }

    private var todayAssessment: PersonalAssessment {
        PersonalAssessmentEngine.evaluate(
            health: healthKit.snapshot,
            weeklyWorkoutCount: weekSummary.weeklySessionCount,
            budget: todayBudget,
            profile: profile
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background

                ScrollView {
                    VStack(spacing: 14) {
                        if let current = activeInProgressSession {
                            inProgressBanner(current)
                        }

                        HStack(spacing: 12) {
                            assessmentCard
                            tearOffCalendarCard
                        }

                        HStack(spacing: 12) {
                            calorieHeroCard
                            muscleRecoveryDarkCard
                        }

                        quickActionsCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle("主页")
            .onAppear {
                profile = BodyProfile.load()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 12) {
                        Button {
                            showAudioSettings = true
                        } label: {
                            Image(systemName: "airpodspro")
                                .foregroundStyle(AppTheme.textPrimary)
                        }
                        .accessibilityLabel("AirPods 播报设置")

                        Button {
                            showAISettings = true
                        } label: {
                            Text("AI")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(
                                    LinearGradient(
                                        colors: [AppTheme.workingBlue, AppTheme.dropsetPurple, AppTheme.sunshineYellow],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .clipShape(Circle())
                        }
                        .accessibilityLabel("AI 引擎设置")
                    }
                }
            }
            .sheet(isPresented: $showMealCapture) { MealCaptureSheet(targetDate: Date()) }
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
                AssessmentDetailSheet(profile: profile)
            }
            .sheet(isPresented: $showWeightLossSheet) {
                WeightLossPlanSheet()
                    .onDisappear { profile = BodyProfile.load() }
            }
            .alert("未能开始训练", isPresented: Binding(
                get: { saveError != nil }, set: { if !$0 { saveError = nil } }
            )) { Button("好", role: .cancel) {} } message: { Text(saveError ?? "") }
            .alert("已有进行中的训练", isPresented: $showConflictAlert) {
                Button("继续当前训练") {
                    if let current = activeInProgressSession {
                        onOpenSession(current)
                    }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("当前一次训练尚未结束，请先继续或结束当前训练。")
            }
        }
    }

    private var assessmentCard: some View {
        Button {
            showAssessmentDetail = true
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Text(todayAssessment.headline)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 10)

                HStack {
                    Text(todayAssessment.score.map { "本机评估 · \($0) 分" } ?? "查看数据与权限")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 158, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(AppTheme.stickyNoteYellow)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.assessment")
        .accessibilityHint("查看今日状态和本机健康分析")
    }

    private var tearOffCalendarCard: some View {
        let now = recordDay
        let monthText = "\(Calendar.current.component(.month, from: now))月"
        let dayText = "\(Calendar.current.component(.day, from: now))"
        let weekdayText = "星期\(Weekday.from(date: now).shortLabel)"

        return Button(action: onSwitchToPlan) {
            VStack(spacing: 0) {
                Text(monthText)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(AppTheme.failureRed)

                VStack(spacing: 4) {
                    Text(weekdayText)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppTheme.warmupAmber)

                    Text(dayText)
                        .font(.system(size: 42, weight: .black, design: .rounded).monospacedDigit())
                        .foregroundStyle(AppTheme.textPrimary)

                    HStack(spacing: 5) {
                        ForEach(Weekday.allCases) { day in
                            let done = weekSummary.completedWeekdays[day] != nil
                            let isToday = day == Weekday.from(date: now)
                            Circle()
                                .fill(done ? AppTheme.failureRed : (isToday ? AppTheme.sunshineYellow : AppTheme.elevatedSurface))
                                .frame(width: isToday ? 8 : 6, height: isToday ? 8 : 6)
                        }
                    }
                    .padding(.top, 2)

                    Text("连续训练 \(weekSummary.streakDays) 天")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.top, 2)
                }
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(Color.white)
            }
            .frame(maxWidth: .infinity, minHeight: 158)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
        }
        .buttonStyle(.plain)
    }

    private var calorieHeroCard: some View {
        let budget = todayBudget
        let hasTarget = profile.showsCalorieTarget
        return Button { showMealCapture = true } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(hasTarget ? (budget.isOverBudget ? "已超出" : "还能吃") : "今日摄入")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Text(hasTarget ? profile.dietGoal.displayName : "记录")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(AppTheme.sunshineYellow.opacity(0.45))
                        .clipShape(Capsule())
                }

                Text("\(Int(hasTarget ? abs(budget.remainingKcal) : budget.consumedKcal))")
                    .font(.system(size: 36, weight: .black, design: .rounded).monospacedDigit())
                    .foregroundStyle(hasTarget && budget.isOverBudget ? AppTheme.failureRed : AppTheme.textPrimary)
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)

                Text(hasTarget ? "千卡 · 目标 \(Int(budget.recommendedMaxKcal))" : (profile.hasProfile ? "千卡 · 仅记录" : "千卡 · 档案待确认"))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(AppTheme.textSecondary)

                Spacer(minLength: 6)

                HStack(spacing: 6) {
                    Label("记一餐", systemImage: "camera.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(AppTheme.textPrimary)
                        .clipShape(Capsule())
                }
            }
            .frame(maxWidth: .infinity, minHeight: 174, alignment: .leading)
            .glassCard(padding: 14)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.meal")
    }

    private var muscleRecoveryDarkCard: some View {
        let displayGroups: [MuscleGroup] = [.chest, .shoulders, .back, .legs]
        let statuses = recoveryStatuses
        let hasRecords = statuses.contains { $0.hoursSinceLastTrained != nil }
        return Button(action: onSwitchToPlan) {
            VStack(alignment: .leading, spacing: 8) {
                Text("恢复估算")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)

                Text(hasRecords ? "按训练间隔估算" : "近 7 天暂无记录")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.neonLime)

                Spacer(minLength: 6)

                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(displayGroups) { group in
                        let match = statuses.first { $0.group == group && $0.hoursSinceLastTrained != nil }
                        let pct = match?.recoveryPercent ?? 0
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(match != nil ? AppTheme.neonLime : Color.white.opacity(0.15))
                                .frame(height: max(18, CGFloat(pct) * 0.62))
                            Text(group.shortLabel)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.85))
                            Text(match == nil ? "—" : "\(pct)%")
                                .font(.system(size: 9).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.55))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 174, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(AppTheme.darkCardSurface)
            )
            .shadow(color: Color.black.opacity(0.14), radius: 12, x: 0, y: 6)
        }
        .buttonStyle(.plain)
    }

    private var quickActionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("快捷开始")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

            HStack(spacing: 10) {
                quickPill(title: "自由开练", icon: "plus.circle.fill", tint: AppTheme.primaryAccent) {
                    if activeInProgressSession != nil {
                        showConflictAlert = true
                        return
                    }
                    let session = WorkoutEngine.createBlankSession()
                    do {
                        try RecordStore.commit(in: modelContext) { modelContext.insert(session) }
                        onOpenSession(session)
                    } catch { saveError = error.localizedDescription }
                }

                quickPill(title: "AI 随手记", icon: "mic.fill", tint: AppTheme.workingBlue) {
                    showAIWorkoutLog = true
                }

                quickPill(title: "减肥定制", icon: "flame.fill", tint: AppTheme.warmupAmber) {
                    showWeightLossSheet = true
                }
            }
        }
        .glassCard()
    }

    private func quickPill(title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(AppTheme.elevatedSurface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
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

                VStack(alignment: .leading, spacing: 3) {
                    Text("训练进行中 · \(session.title)")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("已完成 \(stats.completedWorkingSets) 正式组 · \(stats.completedWarmupSets) 热身组")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer()

                Text("继续")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(AppTheme.sunshineYellow)
                    .clipShape(Capsule())
            }
            .glassCard(padding: 14)
        }
        .buttonStyle(.plain)
    }
}
