import SwiftData
import SwiftUI

struct AIWeeklyPlanSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var aiConfig: AIConfigurationStore
    @EnvironmentObject private var healthKit: HealthKitService
    @EnvironmentObject private var watchSync: WatchSyncManager

    @Query private var existingPlans: [WeeklyPlan]
    @Query(sort: \WorkoutTemplate.updatedAt, order: .reverse) private var allTemplates: [WorkoutTemplate]

    @State private var profile = BodyProfile.load()
    @State private var daysPerWeek = 4
    @State private var scene: TemplateScene = .gym
    @State private var extraNotes = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var draft: WeeklyPlanDraft?
    @State private var showAISettings = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background

                ScrollView {
                    VStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("根据你的个人档案与恢复状态排一周训练")
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)

                            Text("当前档案：\(profile.sex.displayName) · \(Int(profile.heightCm))cm · \(String(format: "%.1f", profile.weightKg))kg · 目标：\(profile.dietGoal.displayName)")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)

                            Stepper("每周训练天数：\(daysPerWeek) 天", value: $daysPerWeek, in: 2...6)
                                .font(.subheadline.weight(.medium))

                            Picker("训练场景", selection: $scene) {
                                ForEach(TemplateScene.allCases) { item in
                                    Text(item.displayName).tag(item)
                                }
                            }
                            .pickerStyle(.segmented)

                            TextField("补充要求（可选，如：侧重胸背、膝盖有旧伤避开大重量深蹲）", text: $extraNotes, axis: .vertical)
                                .lineLimit(2...4)
                                .padding(10)
                                .background(AppTheme.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                            Button {
                                Task { await generatePlan() }
                            } label: {
                                HStack {
                                    if isLoading { ProgressView().tint(.black) }
                                    else { Image(systemName: "sparkles") }
                                    Text(isLoading ? "AI 编排整周计划中..." : "让 AI 帮我排一周训练")
                                }
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(AppTheme.sunshineYellow)
                                .foregroundStyle(AppTheme.textPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .disabled(isLoading)
                            .buttonStyle(.plain)
                        }
                        .glassCard()

                        if isLoading {
                            AIThinkingCard(scene: .workoutPlan)
                        }

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.caption)
                                .foregroundStyle(AppTheme.failureRed)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .glassCard()
                        }

                        if let currentDraft = draft {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(currentDraft.name)
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.textPrimary)
                                if !currentDraft.goalSummary.isEmpty {
                                    Text(currentDraft.goalSummary)
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.textSecondary)
                                }

                                ForEach(currentDraft.days) { day in
                                    HStack {
                                        Text(day.weekday.fullLabel)
                                            .font(.caption.weight(.bold))
                                            .frame(width: 38, alignment: .leading)
                                            .foregroundStyle(day.isRestDay ? AppTheme.textTertiary : AppTheme.textPrimary)

                                        Text(day.label)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(day.isRestDay ? AppTheme.textTertiary : AppTheme.textPrimary)

                                        Spacer()

                                        if let tpl = day.templateDraft {
                                            Text("\(tpl.exercises.count) 动作")
                                                .font(.caption2.monospacedDigit())
                                                .foregroundStyle(AppTheme.workingBlue)
                                        } else {
                                            Text("恢复")
                                                .font(.caption2)
                                                .foregroundStyle(AppTheme.textTertiary)
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }

                                Button {
                                    saveWeeklyPlan(currentDraft)
                                } label: {
                                    Text("确认启用周计划并同步到手表")
                                        .font(.headline)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 13)
                                        .background(AppTheme.primaryAccent)
                                        .foregroundStyle(.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                            .glassCard()
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("AI 个性化周计划")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAISettings = true } label: {
                        Image(systemName: "gearshape")
                            .foregroundStyle(AppTheme.workingBlue)
                    }
                }
            }
            .sheet(isPresented: $showAISettings) {
                AISettingsSheet()
            }
        }
    }

    @MainActor
    private func generatePlan() async {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        do {
            draft = try await aiConfig.makeProvider().generateWeeklyPlan(
                profile: profile,
                health: healthKit.snapshot,
                daysPerWeek: daysPerWeek,
                scene: scene,
                extraNotes: extraNotes
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveWeeklyPlan(_ currentDraft: WeeklyPlanDraft) {
        for old in existingPlans {
            modelContext.delete(old)
        }
        let materialized = AIDraftParser.materializeWeeklyPlan(from: currentDraft)
        modelContext.insert(materialized.plan)
        for tpl in materialized.templates {
            modelContext.insert(tpl)
        }
        try? modelContext.save()
        watchSync.syncTemplates(allTemplates + materialized.templates)
        dismiss()
    }
}

struct WeightLossPlanSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var aiConfig: AIConfigurationStore
    @EnvironmentObject private var healthKit: HealthKitService
    @EnvironmentObject private var watchSync: WatchSyncManager

    @Query private var existingPlans: [WeeklyPlan]
    @Query(sort: \WorkoutTemplate.updatedAt, order: .reverse) private var allTemplates: [WorkoutTemplate]

    @State private var profile = BodyProfile.load()
    @State private var targetWeightKg: Double = 65
    @State private var durationWeeks: Int = 8
    @State private var experienceLevel: String = "有一定基础"
    @State private var daysPerWeek: Int = 4
    @State private var scene: TemplateScene = .gym
    @State private var dietHabit: String = "外食为主，希望控油控碳水"

    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var generatedPlanDraft: WeeklyPlanDraft?
    @State private var dietAdviceText: String?
    @State private var showWeightLossEvidence = false

    private let experienceOptions = ["新手零基础", "有一定基础", "经常锻炼"]

    private var computedDailyDeficit: Int {
        let weightDiff = max(0, profile.weightKg - targetWeightKg)
        guard weightDiff > 0, durationWeeks > 0 else { return -450 }
        let rawDeficit = Int((weightDiff * 7700.0) / Double(durationWeeks * 7))
        return -min(700, max(300, rawDeficit))
    }

    private var previewBudget: DailyCalorieBudget {
        var previewProfile = profile
        previewProfile.dietGoal = .weightLoss
        previewProfile.customDeltaKcal = computedDailyDeficit
        return NutritionCalculator.calculateDailyBudget(
            profile: previewProfile,
            todayWorkoutBurnKcal: 0,
            todayConsumedKcal: 0
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background

                ScrollView {
                    VStack(spacing: 16) {
                        VStack(spacing: 8) {
                            Text("科学减肥每日建议热量上限")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                            Text("\(Int(previewBudget.recommendedMaxKcal)) kcal")
                                .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("每日热量缺口 \(computedDailyDeficit) kcal · 三餐参考：早 \(Int(previewBudget.recommendedMaxKcal * 0.30)) / 午 \(Int(previewBudget.recommendedMaxKcal * 0.40)) / 晚 \(Int(previewBudget.recommendedMaxKcal * 0.30))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(AppTheme.textSecondary)
                                .multilineTextAlignment(.center)

                            Button {
                                showWeightLossEvidence = true
                            } label: {
                                Label("查看科学减肥与热量缺口依据", systemImage: "book.closed")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(AppTheme.workingBlue)
                            }
                            .buttonStyle(.plain)
                        }
                        .frame(maxWidth: .infinity)
                        .glassCard()

                        VStack(alignment: .leading, spacing: 12) {
                            Text("1. 减肥目标与周期")
                                .font(.headline)
                            Stepper("当前体重：\(String(format: "%.1f", profile.weightKg)) kg", value: $profile.weightKg, in: 40...180, step: 0.5)
                            Stepper("目标体重：\(String(format: "%.1f", targetWeightKg)) kg", value: $targetWeightKg, in: 38...150, step: 0.5)
                            Stepper("计划周期：\(durationWeeks) 周", value: $durationWeeks, in: 2...24)
                        }
                        .font(.subheadline)
                        .glassCard()

                        VStack(alignment: .leading, spacing: 12) {
                            Text("2. 训练基础与饮食习惯")
                                .font(.headline)

                            Picker("运动基础", selection: $experienceLevel) {
                                ForEach(experienceOptions, id: \.self) { level in
                                    Text(level).tag(level)
                                }
                            }
                            .pickerStyle(.segmented)

                            Stepper("每周可练：\(daysPerWeek) 天", value: $daysPerWeek, in: 2...6)

                            Picker("训练场景", selection: $scene) {
                                ForEach(TemplateScene.allCases) { item in
                                    Text(item.displayName).tag(item)
                                }
                            }
                            .pickerStyle(.segmented)

                            TextField("饮食习惯或忌口", text: $dietHabit)
                                .padding(10)
                                .background(AppTheme.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .font(.subheadline)
                        .glassCard()

                        VStack(spacing: 10) {
                            Button {
                                applyCalorieGoalOnly()
                            } label: {
                                Text("先启用每日减肥热量目标（离线可用）")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(AppTheme.elevatedSurface)
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)

                            Button {
                                Task { await generateFullWeightLossPlan() }
                            } label: {
                                HStack {
                                    if isLoading { ProgressView().tint(.black) }
                                    else { Image(systemName: "sparkles") }
                                    Text(isLoading ? "生成训练+饮食减肥方案中..." : "AI 生成整周减肥训练 + 饮食方案")
                                }
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(AppTheme.sunshineYellow)
                                .foregroundStyle(AppTheme.textPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .disabled(isLoading)
                            .buttonStyle(.plain)
                        }
                        .glassCard()

                        if isLoading {
                            AIThinkingCard(scene: .workoutPlan)
                        }

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.caption)
                                .foregroundStyle(AppTheme.failureRed)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .glassCard()
                        }

                        if let dietAdviceText {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("AI 减肥饮食执行建议")
                                    .font(.headline)
                                Text(dietAdviceText)
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .glassCard()
                        }

                        if let planDraft = generatedPlanDraft {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("生成的减肥周计划：\(planDraft.name)")
                                    .font(.headline)
                                ForEach(planDraft.days) { day in
                                    HStack {
                                        Text(day.weekday.fullLabel).font(.caption.weight(.bold)).frame(width: 36, alignment: .leading)
                                        Text(day.label).font(.subheadline)
                                        Spacer()
                                        Text(day.isRestDay ? "恢复" : "\(day.templateDraft?.exercises.count ?? 0) 动作")
                                            .font(.caption2)
                                            .foregroundStyle(AppTheme.textSecondary)
                                    }
                                }

                                Button {
                                    confirmSaveWeightLossPlan(planDraft)
                                } label: {
                                    Text("确认启用减肥方案并同步手表模板")
                                        .font(.headline)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 13)
                                        .background(AppTheme.primaryAccent)
                                        .foregroundStyle(.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                            .glassCard()
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("减肥专属方案定制")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                targetWeightKg = max(42, (profile.weightKg - 5).rounded())
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            .sheet(isPresented: $showWeightLossEvidence) {
                ScienceEvidenceSheet(initialTopic: ScienceEvidenceLibrary.topics(for: .weightLoss).first)
            }
        }
    }

    private func applyCalorieGoalOnly() {
        profile.dietGoal = .weightLoss
        profile.customDeltaKcal = computedDailyDeficit
        profile.save()
        dismiss()
    }

    @MainActor
    private func generateFullWeightLossPlan() async {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        var targetProfile = profile
        targetProfile.dietGoal = .weightLoss
        targetProfile.customDeltaKcal = computedDailyDeficit

        let notes = "减肥专项：当前\(String(format: "%.1f", profile.weightKg))kg，目标\(String(format: "%.1f", targetWeightKg))kg，周期\(durationWeeks)周，运动基础：\(experienceLevel)，饮食习惯：\(dietHabit)。优先保肌减重与关节友好。"

        let provider = aiConfig.makeProvider()
        do {
            async let planTask = provider.generateWeeklyPlan(
                profile: targetProfile,
                health: healthKit.snapshot,
                daysPerWeek: daysPerWeek,
                scene: scene,
                extraNotes: notes
            )
            let dietContext = "减肥目标：\(notes)，每日建议上限 \(Int(previewBudget.recommendedMaxKcal)) kcal。请给出早中晚三餐具体搭配建议与控卡注意事项。"
            async let adviceTask = provider.generatePersonalAdvice(context: dietContext)

            let (plan, advice) = try await (planTask, adviceTask)
            generatedPlanDraft = plan
            dietAdviceText = advice
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func confirmSaveWeightLossPlan(_ planDraft: WeeklyPlanDraft) {
        profile.dietGoal = .weightLoss
        profile.customDeltaKcal = computedDailyDeficit
        profile.save()

        for old in existingPlans {
            modelContext.delete(old)
        }
        let materialized = AIDraftParser.materializeWeeklyPlan(from: planDraft)
        modelContext.insert(materialized.plan)
        for tpl in materialized.templates {
            modelContext.insert(tpl)
        }
        try? modelContext.save()
        watchSync.syncTemplates(allTemplates + materialized.templates)
        dismiss()
    }
}
