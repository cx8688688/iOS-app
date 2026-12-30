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
                    VStack(spacing: 14) {
                        HStack(spacing: 12) {
                            dietSummaryCard(day.budget, count: day.meals.count)
                            weightCard
                        }
                        .staggeredEntrance(0)

                        weeklyBarsCard(week)
                            .staggeredEntrance(1)

                        todayReadinessCard(assessment)
                            .staggeredEntrance(2)

                        Picker("明细切换", selection: $selectedSection) {
                            Text("训练历史 (\(completedSessions.count))").tag(0)
                            Text("今日饮食 (\(day.meals.count))").tag(1)
                        }
                        .pickerStyle(.segmented)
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
                    .padding(.vertical, 12)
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
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("今日饮食", systemImage: "flame.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.warmupAmber)
                    Spacer()
                    Image(systemName: "plus")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.warmupAmber)
                        .frame(width: 28, height: 28)
                        .liquidGlassCapsule()
                }

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("\(Int(budget.consumedKcal))")
                        .font(.title2.weight(.black).monospacedDigit())
                        .foregroundStyle(AppTheme.textPrimary)
                        .contentTransition(.numericText())
                    Text(profile.showsCalorieTarget ? "/ \(Int(budget.recommendedMaxKcal))" : "kcal")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(AppTheme.warmupAmber)
                }

                if profile.showsCalorieTarget {
                    ProgressView(value: budget.progressFraction)
                        .tint(budget.isOverBudget ? AppTheme.failureRed : AppTheme.warmupAmber)
                }

                Spacer(minLength: 4)

                Text(profile.showsCalorieTarget ? "\(budget.consumedRatio.formatted(.percent.precision(.fractionLength(0...1)))) · 今日 \(count) 餐" : "今日 \(count) 餐")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
            .glassCard(padding: 14)
        }
        .buttonStyle(LiquidPressButtonStyle())
    }

    private var weightCard: some View {
        Button {
            guard profile.hasProfile else { showBodyProfile = true; return }
            weightInputText = String(format: "%.1f", profile.weightKg)
            showWeightEditor = true
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("体重记录")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Image(systemName: "plus")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.primaryAccent)
                        .frame(width: 28, height: 28)
                        .liquidGlassCapsule()
                }

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(profile.hasProfile ? String(format: "%.1f", profile.weightKg) : "—")
                        .font(.title2.weight(.black).monospacedDigit())
                        .foregroundStyle(AppTheme.textPrimary)
                        .contentTransition(.numericText())
                    Text("kg")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Text(profile.showsCalorieTarget ? "模式：\(profile.dietGoal.displayName)" : (profile.hasProfile ? "当前档案" : "填写身体档案"))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.primaryAccent)

                Spacer(minLength: 4)

                Text("轻点更新体重")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
            .glassCard(padding: 14)
        }
        .buttonStyle(LiquidPressButtonStyle())
    }

    private func weeklyBarsCard(_ weekSummary: WeeklyTrainingSummary) -> some View {
        let maxMinutes = max(30, weekSummary.dailyMinutes.values.max() ?? 30)
        let today = Weekday.from(date: recordDay)
        return HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("训练记录")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(weekSummary.weeklySessionCount)")
                        .font(.system(size: 32, weight: .black, design: .rounded).monospacedDigit())
                        .foregroundStyle(AppTheme.textPrimary)
                        .contentTransition(.numericText())
                    Text("次 本周")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Text("本周共 \(weekSummary.weeklyTotalMinutes) 分钟")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer()

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Weekday.allCases) { day in
                    let mins = weekSummary.dailyMinutes[day] ?? 0
                    let isToday = day == today
                    let barHeight = mins > 0 ? max(16, CGFloat(mins) / CGFloat(maxMinutes) * 52) : 10
                    VStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                            .fill(mins > 0 ? AppTheme.sunshineYellow : (isToday ? Color.black.opacity(0.16) : Color.black.opacity(0.08)))
                            .frame(width: 10, height: barHeight)
                        Text(day.shortLabel)
                            .font(.system(size: 9, weight: isToday ? .bold : .medium))
                            .foregroundStyle(isToday ? AppTheme.textPrimary : AppTheme.textTertiary)
                    }
                }
            }
            .frame(height: 70, alignment: .bottom)
        }
        .glassCard()
    }

    private func todayReadinessCard(_ assessment: PersonalAssessment) -> some View {
        Button {
            showAssessmentSheet = true
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text("今日状态")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                    Text(assessment.level.rawValue)
                        .font(.title3.weight(.black))
                        .foregroundStyle(AppTheme.textPrimary)
                    if let sleep = healthKit.snapshot.lastNightSleepHours {
                        Text("昨晚睡了 \(String(format: "%.1f", sleep)) 小时")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textSecondary)
                    } else {
                        Text("轻点查看数据与权限")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .glassCard()
        }
        .buttonStyle(LiquidPressButtonStyle())
    }

    private var trainingHistoryList: some View {
        VStack(spacing: 10) {
            if completedSessions.isEmpty {
                Text("暂无训练历史，完成一次训练后将展示在这里。")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .glassCard()
            } else {
                ForEach(completedSessions) { session in
                    let stats = WorkoutEngine.calculateStats(for: session)
                    NavigationLink {
                        SessionDetailView(session: session)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(session.title)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text("\(session.startedAt.formatted(date: .abbreviated, time: .shortened)) · 正式 \(stats.completedWorkingSets) 组 · 热身 \(stats.completedWarmupSets) 组")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            Spacer()
                            Text(Formatters.volume(stats.workingVolumeKg))
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .foregroundStyle(AppTheme.primaryAccent)
                        }
                        .glassCard(padding: 14)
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
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(AppTheme.sunshineYellow)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)

            if todayMeals.isEmpty {
                Text("今日尚未记录饮食。")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .glassCard()
            } else {
                ForEach(todayMeals) { meal in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(meal.mealType.displayName)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.workingBlue)
                            Text(meal.sortedItems.map(\.name).joined(separator: "、"))
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text("\(Int(meal.totalKcal.rounded())) kcal")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(AppTheme.warmupAmber)
                    }
                    .glassCard(padding: 14)
                }
            }
        }
    }
}
