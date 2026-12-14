import SwiftData
import SwiftUI

struct AIWeeklyPlanSheet: View {
    @State private var input = WeeklyPlanInput(
        daysPerWeek: 4, scene: .gym, goal: BodyProfile.load().dietGoal, extraNotes: ""
    )
    @State private var isLoading = false
    @State private var showSettings = false
    @State private var proposal: WeekProposal?

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background
                ScrollView {
                    VStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("这一周怎么练").font(.headline)
                            Picker("训练目标", selection: $input.goal) {
                                ForEach(DietGoalMode.allCases) { goal in
                                    Text(goal.displayName).tag(goal)
                                }
                            }
                            .pickerStyle(.segmented)
                            TrainingScheduleFields(days: $input.daysPerWeek, scene: $input.scene)
                            TextField("例如，周三休息，每次 45 分钟，优先胸背", text: $input.extraNotes, axis: .vertical)
                                .lineLimit(2...5)
                                .textFieldStyle(.roundedBorder)
                                .accessibilityLabel("补充训练要求")
                            Text("此处的目标只用于排计划。身体档案和苹果健康数据不会自动发送。")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        .glassCard()
                        .disabled(isLoading)
                        WeeklyPlanComposer(input: input, isLoading: $isLoading, proposal: $proposal)
                    }
                    .padding()
                }
            }
            .navigationTitle("AI 周计划")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(DraftDismissal(hasUnsavedInput: proposal != nil || isLoading || !input.extraNotes.isEmpty))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("AI 设置")
                        .disabled(isLoading)
                }
            }
            .sheet(isPresented: $showSettings) { AISettingsSheet() }
        }
    }
}

private struct TrainingScheduleFields: View {
    @Binding var days: Int
    @Binding var scene: TemplateScene

    var body: some View {
        Stepper("每周训练 \(days) 天", value: $days, in: 2...6)
        Picker("训练场景", selection: $scene) {
            ForEach(TemplateScene.allCases) { item in
                Text(item.displayName).tag(item)
            }
        }
        .pickerStyle(.segmented)
    }
}

private struct WeekProposal {
    var draft: WeeklyPlanDraft
    let input: WeeklyPlanInput
    let dietaryRequest: String?
}

private struct WeeklyPlanComposer: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var existingPlans: [WeeklyPlan]

    let input: WeeklyPlanInput
    var dietaryRequest: String?
    @Binding var isLoading: Bool
    @Binding var proposal: WeekProposal?
    var onActivated: () -> Void = {}

    @State private var errorMessage: String?
    @State private var saveError: String?
    @State private var showReplaceConfirmation = false
    @State private var didSave = false

    private var inputChanged: Bool {
        proposal?.input != input || proposal?.dietaryRequest != dietaryRequest
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            AIRequestButton(
                title: dietaryRequest == nil ? "生成一周训练计划" : "生成训练计划和饮食建议",
                userText: input.userText, secondRequestText: dietaryRequest,
                replacesDraft: proposal != nil,
                isLoading: $isLoading, errorMessage: $errorMessage
            ) { provider in
                var result = try await provider.generateWeeklyPlan(input)
                if let dietaryRequest {
                    do {
                        result.dietAdvice = try await provider.generatePersonalAdvice(text: dietaryRequest)
                    } catch {
                        try Task.checkCancellation()
                        errorMessage = "训练计划已生成。饮食建议未生成，可先保存训练计划。\(error.localizedDescription)"
                    }
                }
                try Task.checkCancellation()
                proposal = WeekProposal(draft: result, input: input, dietaryRequest: dietaryRequest)
            }

            if isLoading { AIThinkingCard(scene: .workoutPlan) }
            if let errorMessage {
                Text(verbatim: errorMessage).font(.footnote).foregroundStyle(AppTheme.failureRed)
            }
            if let editing = Binding($proposal) {
                WeeklyPlanEditor(draft: editing.draft)
                    .glassCard()
                    .disabled(isLoading || didSave)

                if inputChanged {
                    Text("要求已更改。请重新生成，或恢复原要求后启用这份草稿。")
                        .font(.footnote).foregroundStyle(AppTheme.failureRed)
                }

                Button {
                    if existingPlans.isEmpty { activate() }
                    else { showReplaceConfirmation = true }
                } label: {
                    Text(dietaryRequest == nil ? "确认启用周计划" : "确认启用周计划和热量目标")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(AppTheme.textPrimary)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(inputChanged || isLoading || didSave)
                Text("每个训练日会生成独立模板。已配对的手表会在可用时接收更新。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .alert("替换当前周计划？", isPresented: $showReplaceConfirmation) {
            Button("替换并启用") { activate() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("旧的周安排和配套建议会被替换，原有训练模板和历史记录将保留。")
        }
        .alert("未能保存周计划", isPresented: Binding(
            get: { saveError != nil }, set: { if !$0 { saveError = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(saveError ?? "")
        }
    }

    private func activate() {
        guard let draft = proposal?.draft, !inputChanged, !didSave, !isLoading else { return }
        do {
            try RecordStore.activate(draft, in: modelContext)
            didSave = true
            onActivated()
            dismiss()
        } catch {
            saveError = "草稿已保留，可以重试。\(error.localizedDescription)"
        }
    }
}

struct WeightLossPlanSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var profile: BodyProfile
    @State private var targetWeightKg: Double
    @State private var durationWeeks = 8
    @State private var experienceLevel = "有一定基础"
    @State private var daysPerWeek = 4
    @State private var scene: TemplateScene = .gym
    @State private var dietHabit = ""
    @State private var isLoading = false
    @State private var showWeightLossEvidence = false
    @State private var showProfile = false
    @State private var proposal: WeekProposal?
    @State private var confirmGoalOnly = false

    init() {
        let profile = BodyProfile.load()
        _profile = State(initialValue: profile)
        _targetWeightKg = State(initialValue: min(150, max(38, (profile.weightKg - 5).rounded())))
    }

    private var targetProfile: BodyProfile {
        var target = profile
        target.dietGoal = .weightLoss
        let deficit = Int(max(0, profile.weightKg - targetWeightKg) * 7700 / Double(durationWeeks * 7))
        target.customDeltaKcal = -min(700, max(300, deficit))
        return target
    }

    private var previewBudget: DailyCalorieBudget {
        NutritionCalculator.calculateDailyBudget(
            profile: targetProfile, todayWorkoutBurnKcal: 0, todayConsumedKcal: 0
        )
    }

    private var input: WeeklyPlanInput {
        WeeklyPlanInput(
            daysPerWeek: daysPerWeek, scene: scene, goal: .weightLoss,
            extraNotes: "计划周期 \(durationWeeks) 周，运动基础为\(experienceLevel)。"
        )
    }

    private var dietaryRequest: String {
        let habit = dietHabit.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = "减重期间每周训练 \(daysPerWeek) 天。请提供三餐搭配参考。"
        return habit.isEmpty ? base : "\(base)\n饮食习惯或忌口：\(habit)"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background
                ScrollView {
                    VStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("减重目标").font(.headline)
                            if !profile.hasProfile {
                                Text("请先核对年龄、身高、体重和日常活动水平，再计算热量目标。")
                                    .font(.subheadline)
                                Button("填写身体档案") { showProfile = true }
                            } else if profile.age < 18 {
                                Text("此热量估算面向成年人。你仍可手动记录饮食。")
                                    .foregroundStyle(AppTheme.textSecondary)
                            } else {
                                Stepper("当前体重 \(profile.weightKg, specifier: "%.1f") kg", value: $profile.weightKg, in: 30...200, step: 0.5)
                                Stepper("目标体重 \(targetWeightKg, specifier: "%.1f") kg", value: $targetWeightKg, in: 38...150, step: 0.5)
                                Stepper("计划周期 \(durationWeeks) 周", value: $durationWeeks, in: 2...24)
                                if targetWeightKg >= profile.weightKg {
                                    Text("减重目标需低于当前体重。").foregroundStyle(AppTheme.failureRed)
                                } else {
                                    Text("本机估算 · 休息日目标").font(.caption).foregroundStyle(.secondary)
                                    Text("\(Int(previewBudget.recommendedMaxKcal)) kcal")
                                        .font(.largeTitle.bold().monospacedDigit())
                                    Text("仅供参考，实际体重变化不一定符合设定周期。体重和计算结果留在本机。")
                                        .font(.footnote).foregroundStyle(.secondary)
                                    Button("查看计算依据") { showWeightLossEvidence = true }
                                        .font(.footnote.bold())
                                    Button("仅启用热量目标（无需 AI）") {
                                        if proposal == nil { saveGoal() }
                                        else { confirmGoalOnly = true }
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                        }
                        .glassCard()
                        .disabled(isLoading)

                        if profile.showsCalorieTarget && targetWeightKg < profile.weightKg {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("训练与饮食偏好").font(.headline)
                                Picker("运动基础", selection: $experienceLevel) {
                                    ForEach(["新手零基础", "有一定基础", "经常锻炼"], id: \.self) { Text($0) }
                                }
                                .pickerStyle(.segmented)
                                TrainingScheduleFields(days: $daysPerWeek, scene: $scene)
                                TextField("饮食习惯或忌口（可选）", text: $dietHabit, axis: .vertical)
                                    .textFieldStyle(.roundedBorder)
                            }
                            .glassCard()
                            .disabled(isLoading)

                            WeeklyPlanComposer(input: input, dietaryRequest: dietaryRequest, isLoading: $isLoading, proposal: $proposal) {
                                targetProfile.save()
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("减重计划")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(DraftDismissal(hasUnsavedInput: proposal != nil || isLoading || !dietHabit.isEmpty))
            .alert("只启用热量目标并放弃新计划草稿？", isPresented: $confirmGoalOnly) {
                Button("只启用热量目标", role: .destructive) { saveGoal() }
                Button("继续编辑", role: .cancel) {}
            }
            .sheet(isPresented: $showProfile, onDismiss: {
                targetWeightKg = min(150, max(38, (profile.weightKg - 5).rounded()))
            }) { BodyProfileSheet(profile: $profile) }
            .sheet(isPresented: $showWeightLossEvidence) {
                ScienceEvidenceSheet(initialTopic: ScienceEvidenceLibrary.topics(for: .weightLoss).first)
            }
        }
    }

    private func saveGoal() {
        targetProfile.save()
        dismiss()
    }
}
