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

    private var todayMeals: [MealEntry] {
        allMeals.filter { Calendar.current.isDate($0.loggedAt, inSameDayAs: recordDay) }
    }

    private var weekSummary: WeeklyTrainingSummary {
        MuscleRecoveryEngine.summarizeCurrentWeek(sessions: completedSessions)
    }

    private var budget: DailyCalorieBudget {
        NutritionCalculator.budget(
            on: recordDay, profile: profile, sessions: completedSessions, meals: allMeals,
            healthKitActiveBurn: healthKit.todayActiveBurnKcal
        )
    }

    private var assessment: PersonalAssessment {
        PersonalAssessmentEngine.evaluate(
            health: healthKit.snapshot,
            weeklyWorkoutCount: weekSummary.weeklySessionCount,
            budget: budget,
            profile: profile
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background

                ScrollView {
                    VStack(spacing: 14) {
                        HStack(spacing: 12) {
                            dietSummaryCard
                            weightCard
                        }

                        weeklyBarsCard

                        todayReadinessCard

                        Picker("明细切换", selection: $selectedSection) {
                            Text("训练历史 (\(completedSessions.count))").tag(0)
                            Text("今日饮食 (\(todayMeals.count))").tag(1)
                        }
                        .pickerStyle(.segmented)

                        if selectedSection == 0 {
                            trainingHistoryList
                        } else {
                            todayMealsList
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
                AssessmentDetailSheet(profile: profile)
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

    private var dietSummaryCard: some View {
        let ratio = budget.recommendedMaxKcal > 0 ? min(1, budget.consumedKcal / budget.recommendedMaxKcal) : 0
        return Button {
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
                        .frame(width: 26, height: 26)
                        .background(AppTheme.elevatedSurface)
                        .clipShape(Circle())
                }

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("\(Int(budget.consumedKcal))")
                        .font(.title2.weight(.black).monospacedDigit())
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(profile.showsCalorieTarget ? "/ \(Int(budget.recommendedMaxKcal))" : "kcal")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(AppTheme.warmupAmber)
                }

                if profile.showsCalorieTarget {
                    ProgressView(value: ratio)
                        .tint(budget.isOverBudget ? AppTheme.failureRed : AppTheme.warmupAmber)
                }

                Text(profile.showsCalorieTarget ? "\(Int(ratio * 100))% · 今日 \(todayMeals.count) 餐" : "今日 \(todayMeals.count) 餐")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(padding: 14)
        }
        .buttonStyle(.plain)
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
                        .frame(width: 26, height: 26)
                        .background(AppTheme.elevatedSurface)
                        .clipShape(Circle())
                }

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(profile.hasProfile ? String(format: "%.1f", profile.weightKg) : "—")
                        .font(.title2.weight(.black).monospacedDigit())
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("kg")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Text(profile.showsCalorieTarget ? "模式：\(profile.dietGoal.displayName)" : (profile.hasProfile ? "当前档案" : "填写身体档案"))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.primaryAccent)

                Text("轻点更新体重")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(padding: 14)
        }
        .buttonStyle(.plain)
    }

    private var weeklyBarsCard: some View {
        let maxMinutes = max(30, weekSummary.dailyMinutes.values.max() ?? 30)
        return HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("训练记录")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(weekSummary.weeklySessionCount)")
                        .font(.system(size: 32, weight: .black, design: .rounded).monospacedDigit())
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("次 本周")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Text("本周共 \(weekSummary.weeklyTotalMinutes) 分钟")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer()

            HStack(alignment: .bottom, spacing: 7) {
                ForEach(Weekday.allCases) { day in
                    let mins = weekSummary.dailyMinutes[day] ?? 0
                    let barHeight = mins > 0 ? max(14, CGFloat(mins) / CGFloat(maxMinutes) * 58) : 8
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(mins > 0 ? AppTheme.sunshineYellow : AppTheme.elevatedSurface)
                        .frame(width: 9, height: barHeight)
                }
            }
            .frame(height: 62, alignment: .bottom)
        }
        .glassCard()
    }

    private var todayReadinessCard: some View {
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
        .buttonStyle(.plain)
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

    private var todayMealsList: some View {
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
