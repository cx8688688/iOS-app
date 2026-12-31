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

                        quickActionsStrip
                            .staggeredEntrance(3)

                        WellbeingShortcuts(profile: $profile)
                            .staggeredEntrance(4)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
            }
            .navigationTitle("主页")
            .onAppear {
                profile = BodyProfile.load()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 10) {
                        Button {
                            showAudioSettings = true
                        } label: {
                            Image(systemName: "airpodspro")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                        }
                        .accessibilityLabel("AirPods 播报设置")

                        Button {
                            showAISettings = true
                        } label: {
                            Text("AI")
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(
                                    ZStack {
                                        Circle()
                                            .fill(
                                                LinearGradient(
                                                    colors: [
                                                        Color(red: 0.34, green: 0.44, blue: 0.98),
                                                        Color(red: 0.64, green: 0.36, blue: 0.94),
                                                        Color(red: 0.96, green: 0.66, blue: 0.24)
                                                    ],
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                )
                                            )
                                        Circle()
                                            .stroke(Color.white.opacity(0.65), lineWidth: 1)
                                    }
                                )
                                .shadow(color: Color(red: 0.56, green: 0.38, blue: 0.95).opacity(0.35), radius: 7, x: 0, y: 2)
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
        let paperInk = Color(red: 0.14, green: 0.13, blue: 0.08)
        let paperSubtle = Color(red: 0.40, green: 0.35, blue: 0.14)

        return Button {
            showAssessmentDetail = true
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.945, green: 0.949, blue: 0.958), Color(red: 0.918, green: 0.923, blue: 0.935)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                            .stroke(Color.white.opacity(0.85), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.036), radius: 12, x: 0, y: 5)

                ZStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(todayAssessment.headline)
                            .font(.system(size: 15.5, weight: .bold))
                            .lineSpacing(3)
                            .foregroundStyle(paperInk)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                            .padding(.top, 4)

                        Spacer(minLength: 4)

                        HStack(spacing: 4) {
                            Text(todayAssessment.score.map { "— 本机评估 · \($0)分" } ?? "— 查看本机数据")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(paperSubtle)
                                .lineLimit(1)
                            Spacer(minLength: 2)
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(paperSubtle)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 1.00, green: 0.945, blue: 0.455),
                                        AppTheme.stickyNoteYellow,
                                        Color(red: 0.975, green: 0.855, blue: 0.285)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .stroke(Color.white.opacity(0.35), lineWidth: 0.5)
                            )
                    )
                    .rotationEffect(.degrees(-1.8))
                    .shadow(color: Color.black.opacity(0.11), radius: 6, x: 1, y: 5)
                    .shadow(color: Color(red: 0.62, green: 0.50, blue: 0.08).opacity(0.12), radius: 2, x: 0, y: 1)

                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.72), Color.white.opacity(0.48)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 46, height: 13)
                        .overlay(
                            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                .stroke(Color.white.opacity(0.45), lineWidth: 0.5)
                        )
                        .rotationEffect(.degrees(1.2))
                        .offset(y: -6)
                        .shadow(color: Color.black.opacity(0.06), radius: 2, y: 1)
                }
                .padding(.horizontal, 12)
                .padding(.top, 14)
                .padding(.bottom, 12)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 168)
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
                RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                    .fill(Color(red: 0.935, green: 0.925, blue: 0.895))
                    .offset(y: 3)
                    .padding(.horizontal, 4)

                VStack(spacing: 0) {
                    ZStack {
                        LinearGradient(
                            colors: [Color(red: 0.85, green: 0.19, blue: 0.17), Color(red: 0.70, green: 0.11, blue: 0.10)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        Text(monthText)
                            .font(.system(size: 12, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(.white)
                    }
                    .frame(height: 29)

                    ZStack(alignment: .top) {
                        LinearGradient(
                            colors: [Color(red: 0.996, green: 0.991, blue: 0.974), Color(red: 0.968, green: 0.958, blue: 0.928)],
                            startPoint: .top,
                            endPoint: .bottom
                        )

                        HStack(spacing: 6) {
                            ForEach(0..<15, id: \.self) { _ in
                                Circle()
                                    .fill(Color.black.opacity(0.14))
                                    .frame(width: 2.2, height: 2.2)
                            }
                        }
                        .padding(.top, 5)

                        HStack(spacing: 64) {
                            Circle()
                                .fill(Color.black.opacity(0.24))
                                .frame(width: 7, height: 7)
                            Circle()
                                .fill(Color.black.opacity(0.24))
                                .frame(width: 7, height: 7)
                        }
                        .padding(.top, 2)

                        VStack(spacing: 0) {
                            Text(weekdayText)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(Color(red: 0.70, green: 0.25, blue: 0.18))
                                .padding(.top, 11)

                            Text(dayText)
                                .font(AppTheme.displayNumber(size: 54))
                                .tracking(-1.5)
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)
                                .padding(.top, -4)

                            Spacer(minLength: 2)

                            HStack(spacing: 6) {
                                ForEach(Weekday.allCases) { day in
                                    let done = weekSummary.completedWeekdays[day] != nil
                                    let isToday = day == Weekday.from(date: now)
                                    if isToday {
                                        Circle()
                                            .fill(done ? AppTheme.failureRed : Color.clear)
                                            .frame(width: 10, height: 10)
                                            .overlay(
                                                Circle()
                                                    .stroke(done ? AppTheme.failureRed : Color.black.opacity(0.45), lineWidth: 1.5)
                                            )
                                    } else {
                                        Circle()
                                            .fill(done ? AppTheme.failureRed : Color.black.opacity(0.13))
                                            .frame(width: 5.5, height: 5.5)
                                    }
                                }
                            }

                            Text("连续训练 \(weekSummary.streakDays) 天")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(AppTheme.textSecondary)
                                .padding(.top, 6)
                                .padding(.bottom, 10)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                        .stroke(Color(red: 0.88, green: 0.86, blue: 0.81).opacity(0.65), lineWidth: 0.75)
                )
                .shadow(color: Color.black.opacity(0.052), radius: 14, x: 0, y: 6)

                HStack(spacing: 64) {
                    calendarRing
                    calendarRing
                }
                .offset(y: 17)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 168)
        }
        .buttonStyle(LiquidPressButtonStyle())
    }

    private var calendarRing: some View {
        Capsule()
            .fill(
                LinearGradient(
                    colors: [Color(white: 0.96), Color(white: 0.62), Color(white: 0.88), Color(white: 0.56)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(width: 6.5, height: 17)
            .overlay(
                Capsule()
                    .stroke(Color.black.opacity(0.18), lineWidth: 0.5)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 2, x: 0, y: 1.5)
    }

    private func calorieHeroCard(_ budget: DailyCalorieBudget) -> some View {
        let hasTarget = profile.showsCalorieTarget
        return Button { showMealCapture = true } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center) {
                    Text(hasTarget ? (budget.isOverBudget ? "已超出" : "还能吃") : "今日摄入")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Text(hasTarget ? profile.dietGoal.displayName : "记录")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(AppTheme.elevatedSurface)
                        .clipShape(Capsule())
                }

                Spacer(minLength: 4)

                Text("\(Int(hasTarget ? abs(budget.remainingKcal) : budget.consumedKcal))")
                    .font(AppTheme.displayNumber(size: 52))
                    .tracking(-1.5)
                    .foregroundStyle(hasTarget && budget.isOverBudget ? AppTheme.failureRed : AppTheme.textPrimary)
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.68)
                    .lineLimit(1)

                Text(hasTarget ? "千卡 · 目标 \(Int(budget.recommendedMaxKcal))" : (profile.hasProfile ? "千卡 · 仅记录" : "千卡 · 档案待确认"))
                    .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(.top, 2)

                Spacer(minLength: 8)

                HStack(spacing: 6) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.black.opacity(0.06))
                                .frame(height: 4.5)
                            let fraction: CGFloat = hasTarget ? CGFloat(min(1.0, max(0.0, budget.progressFraction))) : 0
                            Capsule()
                                .fill(budget.isOverBudget ? AppTheme.failureRed : AppTheme.warmupAmber)
                                .frame(width: max(fraction > 0 ? 10 : 4.5, geo.size.width * fraction), height: 4.5)
                        }
                    }
                    .frame(height: 4.5)

                    HStack(spacing: 3.5) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 9.5, weight: .semibold))
                        Text("记一餐")
                            .font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4.5)
                    .background(AppTheme.elevatedSurface)
                    .clipShape(Capsule())
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .glassCard(padding: 0)
            .frame(height: 168)
        }
        .buttonStyle(LiquidPressButtonStyle())
        .accessibilityIdentifier("home.meal")
    }

    private var muscleRecoveryDarkCard: some View {
        let displayGroups: [MuscleGroup] = [.chest, .shoulders, .back, .legs]
        let statuses = MuscleRecoveryEngine.evaluateRecovery(sessions: completedSessions)
        let hasRecords = statuses.contains { $0.hoursSinceLastTrained != nil }
        let recommended = MuscleRecoveryEngine.recommendedGroupToday(from: statuses)

        return Button(action: onSwitchToPlan) {
            VStack(alignment: .leading, spacing: 4) {
                Text("肌肉恢复")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)

                recoverySubtitle(hasRecords: hasRecords, recommended: recommended)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)

                Spacer(minLength: 8)

                HStack(alignment: .bottom, spacing: 7) {
                    ForEach(displayGroups) { group in
                        let match = statuses.first { $0.group == group && $0.hoursSinceLastTrained != nil }
                        let pct = match?.recoveryPercent ?? 0
                        let isRecommended = hasRecords && group == recommended

                        VStack(spacing: 5) {
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                                    .fill(Color.white.opacity(0.055))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                                            .stroke(
                                                isRecommended
                                                    ? AppTheme.neonLime.opacity(0.75)
                                                    : (match != nil ? AppTheme.primaryAccent.opacity(0.45) : Color.white.opacity(0.14)),
                                                lineWidth: isRecommended ? 1.25 : 0.9
                                            )
                                    )

                                if match != nil {
                                    RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: isRecommended
                                                    ? [AppTheme.neonLime, Color(red: 0.56, green: 0.92, blue: 0.20)]
                                                    : [Color(red: 0.20, green: 0.84, blue: 0.48), Color(red: 0.08, green: 0.64, blue: 0.34)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .frame(height: max(16, CGFloat(pct) * 0.68))
                                        .padding(2)
                                } else {
                                    RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [AppTheme.neonLime.opacity(0.16), AppTheme.primaryAccent.opacity(0.04)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .frame(height: 18)
                                        .padding(2)
                                }
                            }
                            .frame(height: 74)

                            HStack(spacing: 2) {
                                Text(group.shortLabel)
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(.white.opacity(isRecommended ? 1.0 : 0.78))
                                if match != nil {
                                    Text("\(pct)")
                                        .font(.system(size: 8.5, weight: .medium).monospacedDigit())
                                        .foregroundStyle(.white.opacity(0.45))
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .frame(height: 168, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.105, green: 0.115, blue: 0.14), AppTheme.darkCardSurface],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                            .stroke(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.16), Color.white.opacity(0.03)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.9
                            )
                    )
            )
            .shadow(color: Color.black.opacity(0.18), radius: 16, x: 0, y: 8)
        }
        .buttonStyle(LiquidPressButtonStyle())
    }

    private func recoverySubtitle(hasRecords: Bool, recommended: MuscleGroup) -> Text {
        if hasRecords {
            let highlight: Text = Text(recommended.shortLabel)
                .foregroundStyle(AppTheme.neonLime)
                .fontWeight(.bold)
            return Text("今天练 \(highlight) 最合适")
                .foregroundStyle(Color.white.opacity(0.55))
        } else {
            let highlight: Text = Text("满电")
                .foregroundStyle(AppTheme.neonLime.opacity(0.88))
                .fontWeight(.semibold)
            return Text("近 7 天暂无记录 · \(highlight)")
                .foregroundStyle(Color.white.opacity(0.48))
        }
    }

    private var quickActionsStrip: some View {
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

            quickPill(title: "AI 随手记", icon: "waveform", tint: AppTheme.textPrimary) {
                showAIWorkoutLog = true
            }

            quickPill(title: "减肥定制", icon: "flame.fill", tint: AppTheme.warmupAmber) {
                showWeightLossSheet = true
            }
        }
    }

    private func quickPill(title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background(
                Capsule()
                    .fill(AppTheme.cardSurface)
                    .overlay(
                        Capsule()
                            .stroke(Color.black.opacity(0.045), lineWidth: 0.75)
                    )
            )
            .shadow(color: Color.black.opacity(0.038), radius: 10, x: 0, y: 4)
        }
        .buttonStyle(LiquidPressButtonStyle())
    }

    private func inProgressBanner(_ session: WorkoutSession) -> some View {
        let stats = WorkoutEngine.calculateStats(for: session)
        return Button {
            onOpenSession(session)
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(AppTheme.primaryAccent.opacity(0.18))
                        .frame(width: 24, height: 24)
                    Circle()
                        .fill(AppTheme.primaryAccent)
                        .frame(width: 8, height: 8)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("训练进行中 · \(session.title)")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                    Text("已完成 \(stats.completedWorkingSets) 正式组 · \(stats.completedWarmupSets) 热身组")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer()

                Text("继续")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(AppTheme.sunshineYellow)
                    .clipShape(Capsule())
            }
            .glassCard(cornerRadius: 22, padding: 13)
        }
        .buttonStyle(LiquidPressButtonStyle())
    }
}
