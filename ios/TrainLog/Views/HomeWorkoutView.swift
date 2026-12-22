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

    var body: some View {
        let week = MuscleRecoveryEngine.summarizeCurrentWeek(sessions: completedSessions)
        let day = NutritionCalculator.dailySummary(
            on: recordDay, profile: profile, sessions: completedSessions, meals: allMeals,
            healthKitActiveBurn: healthKit.todayActiveBurnKcal
        )
        let assessment = PersonalAssessmentEngine.evaluate(
            health: healthKit.snapshot, weeklyWorkoutCount: week.weeklySessionCount,
            budget: day.budget, mealCount: day.meals.count, profile: profile
        )
        NavigationStack {
            ZStack {
                AppTheme.background

                ScrollView {
                    VStack(spacing: 12) {
                        if let current = activeInProgressSession {
                            inProgressBanner(current)
                                .staggeredEntrance(0)
                        }

                        HStack(spacing: 12) {
                            assessmentCard(assessment)
                            tearOffCalendarCard(week)
                        }
                        .staggeredEntrance(1)

                        HStack(spacing: 12) {
                            calorieHeroCard(day.budget)
                            muscleRecoveryDarkCard
                        }
                        .staggeredEntrance(2)

                        quickActionsCard
                            .staggeredEntrance(3)

                        WellbeingShortcuts(profile: $profile)
                            .staggeredEntrance(4)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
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
                AssessmentDetailSheet(profile: $profile)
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

    private func assessmentCard(_ todayAssessment: PersonalAssessment) -> some View {
        Button {
            showAssessmentDetail = true
        } label: {
            ZStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(todayAssessment.headline)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                        .padding(.top, 4)

                    Spacer(minLength: 10)

                    HStack {
                        Text(todayAssessment.score.map { "— 本机评估 · \($0)分" } ?? "— 查看数据与权限")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, minHeight: 146, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 1.0, green: 0.96, blue: 0.68), Color(red: 0.99, green: 0.91, blue: 0.50)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(Color.white.opacity(0.65), lineWidth: 1)
                        )
                )
                .rotationEffect(.degrees(-1.4))
                .shadow(color: Color(red: 0.65, green: 0.52, blue: 0.12).opacity(0.16), radius: 10, x: 0, y: 6)

                // Translucent frosted tape strip at top
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(Color.white.opacity(0.62))
                    .frame(width: 44, height: 11)
                    .offset(y: -4)
                    .shadow(color: Color.black.opacity(0.06), radius: 2, y: 1)
            }
            .padding(.top, 4)
        }
        .buttonStyle(LiquidPressButtonStyle())
        .accessibilityIdentifier("home.assessment")
        .accessibilityHint("查看今日状态和本机健康分析")
    }

    private func tearOffCalendarCard(_ weekSummary: WeeklyTrainingSummary) -> some View {
        let now = recordDay
        let monthText = "\(Calendar.current.component(.month, from: now))月"
        let dayText = "\(Calendar.current.component(.day, from: now))"
        let weekdayText = "星期\(Weekday.from(date: now).shortLabel)"

        return Button(action: onSwitchToPlan) {
            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    Text(monthText)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(
                            LinearGradient(
                                colors: [Color(red: 0.86, green: 0.22, blue: 0.20), Color(red: 0.74, green: 0.14, blue: 0.14)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    VStack(spacing: 3) {
                        Text(weekdayText)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AppTheme.warmupAmber)

                        Text(dayText)
                            .font(.system(size: 40, weight: .black, design: .rounded).monospacedDigit())
                            .foregroundStyle(AppTheme.textPrimary)

                        HStack(spacing: 5) {
                            ForEach(Weekday.allCases) { day in
                                let done = weekSummary.completedWeekdays[day] != nil
                                let isToday = day == Weekday.from(date: now)
                                Circle()
                                    .fill(done ? AppTheme.failureRed : (isToday ? AppTheme.sunshineYellow : Color.black.opacity(0.10)))
                                    .frame(width: isToday ? 8 : 6, height: isToday ? 8 : 6)
                            }
                        }
                        .padding(.top, 2)

                        Text("连续训练 \(weekSummary.streakDays) 天")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textSecondary)
                            .padding(.top, 2)
                    }
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: .infinity, minHeight: 146, alignment: .top)
                .background(.ultraThinMaterial)
                .background(Color.white.opacity(0.84))
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.white.opacity(0.9), lineWidth: 1.1)
                )
                .shadow(color: Color.black.opacity(0.06), radius: 12, x: 0, y: 6)

                // Metallic silver calendar binding rings
                HStack(spacing: 52) {
                    calendarRing
                    calendarRing
                }
                .offset(y: -2)
            }
            .padding(.top, 4)
        }
        .buttonStyle(LiquidPressButtonStyle())
    }

    private var calendarRing: some View {
        Capsule()
            .fill(
                LinearGradient(
                    colors: [Color(white: 0.94), Color(white: 0.68), Color(white: 0.88)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: 7, height: 15)
            .shadow(color: Color.black.opacity(0.22), radius: 2, y: 1)
    }

    private func calorieHeroCard(_ budget: DailyCalorieBudget) -> some View {
        let hasTarget = profile.showsCalorieTarget
        return Button { showMealCapture = true } label: {
            VStack(alignment: .leading, spacing: 6) {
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
                    .font(.system(size: 42, weight: .black, design: .rounded).monospacedDigit())
                    .foregroundStyle(hasTarget && budget.isOverBudget ? AppTheme.failureRed : AppTheme.textPrimary)
                    .minimumScaleFactor(0.72)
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
                        .padding(.vertical, 9)
                        .background(AppTheme.textPrimary)
                        .clipShape(Capsule())
                }
            }
            .frame(maxWidth: .infinity, minHeight: 152, alignment: .leading)
            .glassCard(padding: 14)
        }
        .buttonStyle(LiquidPressButtonStyle())
        .accessibilityIdentifier("home.meal")
    }

    private var muscleRecoveryDarkCard: some View {
        let displayGroups: [MuscleGroup] = [.chest, .shoulders, .back, .legs]
        let statuses = MuscleRecoveryEngine.evaluateRecovery(sessions: completedSessions)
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
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(Color.white.opacity(0.08))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .stroke(
                                                (match != nil ? AppTheme.neonLime : Color.white).opacity(match != nil ? 0.55 : 0.16),
                                                lineWidth: 1
                                            )
                                    )
                                    .frame(height: 54)

                                if match != nil {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [AppTheme.neonLime, AppTheme.primaryAccent],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .frame(height: max(12, CGFloat(pct) * 0.52))
                                        .padding(1.5)
                                }
                            }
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
            .frame(maxWidth: .infinity, minHeight: 180, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.11, green: 0.13, blue: 0.16), AppTheme.darkCardSurface],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(Color.white.opacity(0.14), lineWidth: 1)
                    )
            )
            .shadow(color: Color.black.opacity(0.16), radius: 14, x: 0, y: 8)
        }
        .buttonStyle(LiquidPressButtonStyle())
    }

    private var quickActionsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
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
        .glassCard(padding: 14)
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
            .padding(.vertical, 10)
            .background(AppTheme.elevatedSurface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(LiquidPressButtonStyle())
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
