import SwiftData
import SwiftUI

struct RecordsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.recordDay) private var recordDay
    @EnvironmentObject private var healthKit: HealthKitService

    @Query(sort: \MealEntry.loggedAt, order: .reverse) private var allMeals: [MealEntry]
    @Query(
        filter: #Predicate<WorkoutSession> { $0.statusRaw == "completed" },
        sort: \WorkoutSession.startedAt,
        order: .reverse
    ) private var completedSessions: [WorkoutSession]

    @State private var profile = BodyProfile.load()
    @State private var showBodyProfile = false
    @State private var selectedSection = 0
    @State private var showDietFullSheet = false
    @State private var showAssessmentSheet = false
    @State private var showWeightEditor = false
    @State private var weightInputText = ""
    @Namespace private var segmentNamespace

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
                        HStack(spacing: 12) {
                            dietSummaryCard(day.budget, count: day.meals.count)
                            weightCard
                        }
                        .staggeredEntrance(0)

                        weeklyBarsCard(week)
                            .staggeredEntrance(1)

                        todayReadinessCard(assessment)
                            .staggeredEntrance(2)

                        segmentSwitcher(
                            historyCount: completedSessions.count,
                            mealCount: day.meals.count
                        )
                        .staggeredEntrance(3)

                        if selectedSection == 0 {
                            trainingHistoryList
                                .staggeredEntrance(4)
                        } else {
                            todayMealsList(day.meals)
                                .staggeredEntrance(4)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
            }
            .navigationTitle("记录")
            .onAppear {
                profile = BodyProfile.load()
            }
            .sheet(isPresented: $showBodyProfile) { BodyProfileSheet(profile: $profile) }
            .sheet(isPresented: $showDietFullSheet) {
                DietView()
                    .onDisappear { profile = BodyProfile.load() }
            }
            .sheet(isPresented: $showAssessmentSheet) {
                AssessmentDetailSheet(profile: $profile)
            }
            .alert("更新当前体重 (kg)", isPresented: $showWeightEditor) {
                TextField("例如：72.5", text: $weightInputText)
                    .keyboardType(.decimalPad)
                Button("保存") {
                    if let val = Double(weightInputText.replacingOccurrences(of: ",", with: ".")), val >= 30, val <= 200 {
                        profile.weightKg = val
                        profile.save()
                    }
                }
                Button("取消", role: .cancel) {}
            }
        }
    }

    private func dietSummaryCard(_ budget: DailyCalorieBudget, count: Int) -> some View {
        Button {
            showDietFullSheet = true
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    HStack(spacing: 5) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(AppTheme.warmupAmber)
                        Text("今日饮食")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                    Spacer()
                    floatingPlusBadge(tint: AppTheme.warmupAmber)
                }

                Spacer(minLength: 6)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(Int(budget.consumedKcal))")
                        .font(AppTheme.displayNumber(size: 34))
                        .tracking(-0.8)
                        .foregroundStyle(AppTheme.textPrimary)
                        .contentTransition(.numericText())
                    Text(profile.showsCalorieTarget ? "/ \(Int(budget.recommendedMaxKcal))" : "kcal")
                        .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(AppTheme.warmupAmber)
                        .lineLimit(1)
                }

                if profile.showsCalorieTarget {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.black.opacity(0.065))
                                .frame(height: 6)
                            let frac = CGFloat(min(1.0, max(0.0, budget.progressFraction)))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: budget.isOverBudget
                                            ? [AppTheme.failureRed, AppTheme.warmupAmber]
                                            : [AppTheme.warmupAmber, AppTheme.sunshineYellow],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(6, geo.size.width * frac), height: 6)
                        }
                    }
                    .frame(height: 6)
                    .padding(.top, 8)
                }

                Spacer(minLength: 8)

                Text(profile.showsCalorieTarget ? "\(budget.consumedRatio.formatted(.percent.precision(.fractionLength(0...1)))) · 今日 \(count) 餐" : "今日 \(count) 餐")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(15)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .glassCard(padding: 0)
            .frame(height: 134)
        }
        .buttonStyle(LiquidPressButtonStyle())
    }

    private var weightCard: some View {
        Button {
            guard profile.hasProfile else { showBodyProfile = true; return }
            weightInputText = String(format: "%.1f", profile.weightKg)
            showWeightEditor = true
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("体重记录")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    floatingPlusBadge(tint: AppTheme.primaryAccent)
                }

                Spacer(minLength: 6)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(profile.hasProfile ? String(format: "%.1f", profile.weightKg) : "—")
                        .font(AppTheme.displayNumber(size: 34))
                        .tracking(-0.8)
                        .foregroundStyle(AppTheme.textPrimary)
                        .contentTransition(.numericText())
                    Text("kg")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Text(profile.showsCalorieTarget ? "模式 · \(profile.dietGoal.displayName)" : (profile.hasProfile ? "当前档案" : "填写身体档案"))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(AppTheme.primaryAccent)
                    .padding(.top, 5)

                Spacer(minLength: 8)

                Text("轻点更新体重")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .padding(15)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .glassCard(padding: 0)
            .frame(height: 134)
        }
        .buttonStyle(LiquidPressButtonStyle())
    }

    private func floatingPlusBadge(tint: Color) -> some View {
        Image(systemName: "plus")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(tint)
            .frame(width: 28, height: 28)
            .background(
                Circle()
                    .fill(Color.white)
                    .overlay(
                        Circle()
                            .stroke(Color.black.opacity(0.06), lineWidth: 0.75)
                    )
                    .shadow(color: Color.black.opacity(0.06), radius: 5, x: 0, y: 2)
            )
    }

    private func weeklyBarsCard(_ weekSummary: WeeklyTrainingSummary) -> some View {
        let maxMinutes = max(30, weekSummary.dailyMinutes.values.max() ?? 30)
        let today = Weekday.from(date: recordDay)
        return HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("训练记录")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(weekSummary.weeklySessionCount)")
                        .font(AppTheme.displayNumber(size: 40))
                        .tracking(-1.0)
                        .foregroundStyle(AppTheme.textPrimary)
                        .contentTransition(.numericText())
                    Text("次 本周")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Text("近 7 天共 \(weekSummary.weeklyTotalMinutes) 分钟")
                    .font(.system(size: 11.5).monospacedDigit())
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer()

            HStack(alignment: .bottom, spacing: 7) {
                ForEach(Weekday.allCases) { day in
                    let mins = weekSummary.dailyMinutes[day] ?? 0
                    let isToday = day == today
                    let barHeight = mins > 0 ? max(18, CGFloat(mins) / CGFloat(maxMinutes) * 60) : 10
                    VStack(spacing: 4) {
                        Capsule()
                            .fill(
                                mins > 0
                                    ? AnyShapeStyle(
                                        LinearGradient(
                                            colors: [Color(red: 1.0, green: 0.87, blue: 0.24), AppTheme.sunshineYellow],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    : AnyShapeStyle(isToday ? Color.black.opacity(0.18) : Color.black.opacity(0.08))
                            )
                            .frame(width: 11, height: barHeight)

                        Circle()
                            .fill(isToday ? AppTheme.textPrimary.opacity(0.55) : Color.clear)
                            .frame(width: 3.5, height: 3.5)
                    }
                }
            }
            .frame(height: 70, alignment: .bottom)
        }
        .glassCard(padding: 18)
    }

    private func todayReadinessCard(_ assessment: PersonalAssessment) -> some View {
        let sleepHours = healthKit.snapshot.lastNightSleepHours
        return Button {
            showAssessmentSheet = true
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("今日状态")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                    Text(assessment.level.rawValue)
                        .font(.system(size: 22, weight: .black))
                        .foregroundStyle(AppTheme.textPrimary)
                    if let sleep = sleepHours {
                        Text("昨晚睡了 \(String(format: "%.1f", sleep)) 小时")
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.textSecondary)
                    } else {
                        Text("轻点查看数据与权限")
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }

                Spacer(minLength: 8)

                sleepPatternMatrix(sleepHours: sleepHours)
            }
            .glassCard(padding: 18)
        }
        .buttonStyle(LiquidPressButtonStyle())
    }

    private func sleepPatternMatrix(sleepHours: Double?) -> some View {
        let hasSleep = sleepHours != nil
        let scale = CGFloat(min(1.15, max(0.75, (sleepHours ?? 7.5) / 8.0)))
        let violet = Color(red: 0.42, green: 0.36, blue: 0.90)
        let sky = Color(red: 0.27, green: 0.72, blue: 0.96)
        let teal = Color(red: 0.17, green: 0.77, blue: 0.65)

        return VStack(alignment: .trailing, spacing: 7) {
            HStack(spacing: 4.5) {
                Capsule().fill(violet).frame(width: 9, height: 8)
                Capsule().fill(violet).frame(width: 15 * scale, height: 8)
                Circle().fill(violet).frame(width: 8, height: 8)
                Capsule().fill(violet).frame(width: 24 * scale, height: 8)
                Capsule().fill(violet).frame(width: 12, height: 8)
            }
            HStack(spacing: 4.5) {
                Capsule().fill(sky).frame(width: 18 * scale, height: 8)
                Capsule().fill(sky).frame(width: 12, height: 8)
                Capsule().fill(sky).frame(width: 26 * scale, height: 8)
                Circle().fill(sky).frame(width: 8, height: 8)
                Capsule().fill(sky).frame(width: 14, height: 8)
            }
            HStack(spacing: 4.5) {
                Capsule().fill(teal).frame(width: 14 * scale, height: 8)
                Circle().fill(teal).frame(width: 8, height: 8)
                Capsule().fill(teal).frame(width: 11, height: 8)
            }
            .padding(.trailing, 34)
        }
        .opacity(hasSleep ? 0.92 : 0.30)
    }

    private func segmentSwitcher(historyCount: Int, mealCount: Int) -> some View {
        let items: [(Int, String)] = [
            (0, "训练历史 (\(historyCount))"),
            (1, "今日饮食 (\(mealCount))")
        ]
        return HStack(spacing: 4) {
            ForEach(items, id: \.0) { tag, title in
                let active = selectedSection == tag
                Button {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.78)) {
                        selectedSection = tag
                    }
                } label: {
                    Text(title)
                        .font(.system(size: 13, weight: active ? .bold : .medium))
                        .foregroundStyle(active ? AppTheme.textPrimary : AppTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background {
                            if active {
                                Capsule()
                                    .fill(Color.white)
                                    .shadow(color: Color.black.opacity(0.06), radius: 6, x: 0, y: 2)
                                    .matchedGeometryEffect(id: "recordsSegment", in: segmentNamespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.048))
        )
    }

    private var trainingHistoryList: some View {
        VStack(spacing: 10) {
            if completedSessions.isEmpty {
                Text("暂无训练历史，完成一次训练后将展示在这里。")
                    .font(.system(size: 12.5))
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .glassCard(padding: 18)
            } else {
                ForEach(completedSessions) { session in
                    let stats = WorkoutEngine.calculateStats(for: session)
                    NavigationLink {
                        SessionDetailView(session: session)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(session.title)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text("\(session.startedAt.formatted(date: .abbreviated, time: .shortened)) · 正式 \(stats.completedWorkingSets) 组 · 热身 \(stats.completedWarmupSets) 组")
                                    .font(.system(size: 11.5).monospacedDigit())
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            Spacer()
                            Text(Formatters.volume(stats.workingVolumeKg))
                                .font(.system(size: 14, weight: .bold).monospacedDigit())
                                .foregroundStyle(AppTheme.primaryAccent)
                        }
                        .glassCard(padding: 15)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func todayMealsList(_ todayMeals: [MealEntry]) -> some View {
        VStack(spacing: 10) {
            Button {
                showDietFullSheet = true
            } label: {
                Label("打开完整饮食热量与 AI 识热量", systemImage: "sparkles")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(AppTheme.sunshineYellow)
                    .clipShape(Capsule())
            }
            .buttonStyle(LiquidPressButtonStyle())

            if todayMeals.isEmpty {
                Text("今日尚未记录饮食。")
                    .font(.system(size: 12.5))
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .glassCard(padding: 18)
            } else {
                ForEach(todayMeals) { meal in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(meal.mealType.displayName)
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(AppTheme.workingBlue)
                            Text(meal.sortedItems.map(\.name).joined(separator: "、"))
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text("\(Int(meal.totalKcal.rounded())) kcal")
                            .font(.system(size: 14, weight: .bold).monospacedDigit())
                            .foregroundStyle(AppTheme.warmupAmber)
                    }
                    .glassCard(padding: 15)
                }
            }
        }
    }
}
