import SwiftData
import SwiftUI

struct DietView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.recordDay) private var recordDay
    @EnvironmentObject private var healthKit: HealthKitService
    @Query(sort: \MealEntry.loggedAt, order: .reverse) private var allMeals: [MealEntry]
    @Query(
        filter: #Predicate<WorkoutSession> { $0.statusRaw == "completed" },
        sort: \WorkoutSession.startedAt,
        order: .reverse
    ) private var completedSessions: [WorkoutSession]

    @State private var historyDate: Date?
    @State private var profile = BodyProfile.load()
    @State private var showBodyProfile = false
    @State private var showAISettings = false
    @State private var showAIMealSheet = false
    @State private var showManualMealSheet = false
    @State private var showEvidenceSheet = false
    @State private var mealToDelete: MealEntry?
    @State private var deleteError: String?
    @State private var historicalActivity: HealthDay?

    private var selectedDate: Date {
        guard let historyDate, historyDate < recordDay else { return recordDay }
        return Calendar.current.startOfDay(for: historyDate)
    }

    private var mealTime: Date {
        selectedDate == recordDay ? Date() : (historyDate ?? selectedDate)
    }

    private var dayMeals: [MealEntry] {
        allMeals.filter { Calendar.current.isDate($0.loggedAt, inSameDayAs: selectedDate) }
    }

    private var budget: DailyCalorieBudget {
        NutritionCalculator.budget(
            on: selectedDate, profile: profile, sessions: completedSessions, meals: dayMeals,
            healthKitActiveBurn: selectedDate == recordDay
                ? healthKit.todayActiveBurnKcal
                : historicalActivity?.activity(on: selectedDate)
        )
    }

    private var progressRatio: Double {
        guard budget.recommendedMaxKcal > 0 else { return 0 }
        return min(1.0, budget.consumedKcal / budget.recommendedMaxKcal)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        dateSelectorRow
                        if profile.showsCalorieTarget {
                            calorieBudgetCard
                        } else {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("已记录 \(Int(budget.consumedKcal)) kcal").font(.title2.bold())
                                if !profile.hasProfile {
                                    Text("先确认身体档案，再查看每日参考目标。你可以直接记录饮食。")
                                        .font(.footnote).foregroundStyle(.secondary)
                                    Button("填写身体档案") { showBodyProfile = true }
                                } else {
                                    Text("未满 18 岁时仅显示已记录的摄入量。").font(.footnote)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .glassCard()
                        }
                        actionButtonsRow
                        mealsListSection
                    }
                    .padding()
                }
            }
            .navigationTitle("饮食热量")
            .task(id: [selectedDate, healthKit.lastRefresh ?? .distantPast]) { await refreshActivity() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 14) {
                        if healthKit.isAvailable {
                            Button {
                                Task { await healthKit.connectOrRefresh() }
                            } label: {
                                Image(systemName: healthKit.hasRequestedAccess ? "heart.fill" : "heart")
                                    .foregroundStyle(healthKit.hasRequestedAccess ? AppTheme.failureRed : AppTheme.textSecondary)
                            }
                            .accessibilityLabel(healthKit.hasRequestedAccess ? "刷新苹果健康" : "连接苹果健康")
                        }

                        Button {
                            showBodyProfile = true
                        } label: {
                            Image(systemName: "person.crop.circle")
                                .foregroundStyle(AppTheme.workingBlue)
                        }
                        .accessibilityLabel("身体档案与目标")

                        Button {
                            showAISettings = true
                        } label: {
                            Image(systemName: "sparkles")
                                .foregroundStyle(AppTheme.primaryAccent)
                        }
                        .accessibilityLabel("AI 引擎设置")
                    }
                }
            }
            .sheet(isPresented: $showBodyProfile) {
                BodyProfileSheet(profile: $profile)
            }
            .sheet(isPresented: $showAISettings) {
                AISettingsSheet()
            }
            .sheet(isPresented: $showAIMealSheet) {
                MealCaptureSheet(targetDate: mealTime)
            }
            .sheet(isPresented: $showManualMealSheet) {
                MealCaptureSheet(targetDate: mealTime, manual: true)
            }
            .sheet(isPresented: $showEvidenceSheet) {
                ScienceEvidenceSheet(initialTopic: ScienceEvidenceLibrary.all.first)
            }
            .alert("确认删除这餐记录？", isPresented: Binding(
                get: { mealToDelete != nil },
                set: { if !$0 { mealToDelete = nil } }
            )) {
                Button("删除", role: .destructive) {
                    if let target = mealToDelete {
                        do {
                            try RecordStore.commit(in: modelContext) { modelContext.delete(target) }
                        } catch {
                            deleteError = error.localizedDescription
                        }
                    }
                    mealToDelete = nil
                }
                Button("取消", role: .cancel) {
                    mealToDelete = nil
                }
            } message: {
                Text("仅删除 Vigor 中的记录。若已同步到苹果健康，需在健康 App 中另行管理。")
            }
            .alert("未能删除这餐", isPresented: Binding(
                get: { deleteError != nil }, set: { if !$0 { deleteError = nil } }
            )) { Button("好", role: .cancel) {} } message: { Text(deleteError ?? "") }
        }
    }

    @MainActor
    private func refreshActivity() async {
        historicalActivity = nil
        let date = selectedDate
        guard date < recordDay, healthKit.hasRequestedAccess else { return }
        let energy = await healthKit.activeBurn(for: date)
        guard !Task.isCancelled, selectedDate == date else { return }
        historicalActivity = HealthDay(date: date, activeKcal: energy, restingBPM: nil)
    }

    private var dateSelectorRow: some View {
        HStack {
            Button {
                if let prev = Calendar.current.date(byAdding: .day, value: -1, to: mealTime) {
                    historyDate = prev
                }
            } label: {
                Image(systemName: "chevron.left")
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(8)
            }
            .accessibilityLabel("前一天")

            Spacer()

            Text(selectedDate == recordDay
                 ? "今天 · \(selectedDate.formatted(date: .abbreviated, time: .omitted))"
                 : selectedDate.formatted(date: .abbreviated, time: .omitted))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer()

            Button {
                if let next = Calendar.current.date(byAdding: .day, value: 1, to: mealTime) {
                    historyDate = next < recordDay ? next : nil
                }
            } label: {
                Image(systemName: "chevron.right")
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(8)
            }
            .disabled(selectedDate == recordDay)
            .accessibilityLabel("后一天")
        }
        .glassCard(padding: 8)
    }

    private var calorieBudgetCard: some View {
        VStack(spacing: 14) {
            Picker("目标模式", selection: Binding(
                get: { profile.dietGoal },
                set: { newGoal in
                    profile.dietGoal = newGoal
                    profile.customDeltaKcal = nil
                    profile.save()
                }
            )) {
                ForEach(DietGoalMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            VStack(spacing: 4) {
                Text(budget.isOverBudget ? "超出当日参考目标" : "当日参考余额")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                Text("\(Int(abs(budget.remainingKcal))) kcal")
                    .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(budget.isOverBudget ? AppTheme.failureRed : AppTheme.primaryAccent)
            }

            ProgressView(value: progressRatio)
                .tint(budget.isOverBudget ? AppTheme.failureRed : AppTheme.primaryAccent)

            HStack(spacing: 0) {
                budgetMetric("参考目标", "\(Int(budget.recommendedMaxKcal))", AppTheme.textPrimary)
                Divider().frame(height: 26).overlay(AppTheme.cardBorder)
                budgetMetric("已摄入", "\(Int(budget.consumedKcal))", AppTheme.workingBlue)
                Divider().frame(height: 26).overlay(AppTheme.cardBorder)
                budgetMetric("额外活动", "+\(Int(budget.workoutBonusKcal))", AppTheme.warmupAmber)
            }

            DisclosureGroup("查看热量计算 · \(budget.sourceLabel)") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("静息估算 \(Int(budget.bmrKcal)) + 日常活动 \(Int(budget.estimatedDailyActivityKcal)) kcal")
                    if let active = budget.healthKitActiveBurn {
                        Text("苹果健康记录 \(Int(active)) kcal，扣除已计入的日常活动后，额外增加 \(Int(budget.workoutBonusKcal)) kcal。")
                    } else {
                        Text("没有当日活动数据，使用已完成训练估算 \(Int(budget.workoutBonusKcal)) kcal。")
                    }
                    Text("目标调整 \(budget.goalDeltaKcal) kcal。结果仅供参考，使用当前档案计算。")
                    if budget.isFloorApplied {
                        Text("已应用程序的估算下限，不能据此判断个人最低摄入需要。")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
                .foregroundStyle(AppTheme.textSecondary)
            }
            .font(.footnote)

            Button {
                showBodyProfile = true
            } label: {
                HStack(spacing: 4) {
                    Text("按 \(Int(profile.heightCm))cm / \(String(format: "%.1f", profile.weightKg))kg · \(profile.dietGoal.displayName)(\(budget.goalDeltaKcal > 0 ? "+\(budget.goalDeltaKcal)" : "\(budget.goalDeltaKcal)")) 计算")
                    Image(systemName: "chevron.right")
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(AppTheme.textTertiary)
            }
            .buttonStyle(.plain)

            Button {
                showEvidenceSheet = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "book.closed.fill")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.workingBlue)
                    Text("查看热量估算方法与适用范围")
                    Spacer()
                    Image(systemName: "chevron.right")
                    Image(systemName: "chevron.right")
                }
                .font(.caption2.weight(.medium))
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.top, 4)
            }
            .buttonStyle(.plain)
        }
        .glassCard()
    }

    private func budgetMetric(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
    }

    private var actionButtonsRow: some View {
        HStack(spacing: 12) {
            Button {
                showAIMealSheet = true
            } label: {
                Label("拍照 / 文字", systemImage: "camera.fill")
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(AppTheme.primaryAccent)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)

            Button {
                showManualMealSheet = true
            } label: {
                Label("手动记一餐", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(AppTheme.elevatedSurface)
                    .foregroundStyle(AppTheme.textPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(AppTheme.cardBorder, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
        }
    }

    private var mealsListSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("当日饮食记录")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

            if dayMeals.isEmpty {
                VStack(spacing: 8) {
                    Text("这一天还没有饮食记录")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                    Text("可用 AI 拍照/文字快速估算热量，或手动录入。")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .frame(maxWidth: .infinity)
                .glassCard()
            } else {
                ForEach(dayMeals) { meal in
                    mealCard(meal)
                }
            }
        }
    }

    private func mealCard(_ meal: MealEntry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(meal.mealType.displayName)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.workingBlue)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(AppTheme.workingBlue.opacity(0.15))
                    .clipShape(Capsule())

                Text(meal.loggedAt.formatted(date: .omitted, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)

                Spacer()

                Text("\(Int(meal.totalKcal.rounded())) kcal")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(AppTheme.primaryAccent)

                Button(role: .destructive) {
                    mealToDelete = meal
                } label: {
                    Image(systemName: "trash")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .buttonStyle(.plain)
            }

            ForEach(meal.sortedItems) { item in
                HStack {
                    Text(item.portion.isEmpty ? item.name : "\(item.name)（\(item.portion)）")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Text("\(Int(item.kcal.rounded())) kcal")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            if !meal.notes.isEmpty {
                Text(verbatim: meal.notes).font(.footnote).foregroundStyle(.secondary)
            }
            if !meal.rawInput.isEmpty {
                DisclosureGroup("原始描述") {
                    Text(verbatim: meal.rawInput).frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(.footnote)
            }
            if let summary = meal.nutrientSummary {
                Text(verbatim: summary)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(AppTheme.textTertiary)
            }
        }
        .glassCard()
    }
}
