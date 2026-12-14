import SwiftUI

struct BodyProfileSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var profile: BodyProfile

    @State private var draftProfile: BodyProfile

    init(profile: Binding<BodyProfile>) {
        self._profile = profile
        self._draftProfile = State(initialValue: profile.wrappedValue)
    }

    private var previewBudget: DailyCalorieBudget {
        NutritionCalculator.calculateDailyBudget(
            profile: draftProfile,
            todayWorkoutBurnKcal: 0,
            todayConsumedKcal: 0
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        if !profile.hasProfile {
                            Text("当前是示例数据。请核对身体信息后保存，档案仅保存在本机。")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        if draftProfile.age >= 18 {
                            VStack(spacing: 8) {
                                Text("休息日热量参考")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textSecondary)
                                Text("\(Int(previewBudget.recommendedMaxKcal)) kcal")
                                    .font(.largeTitle.weight(.bold).monospacedDigit())
                                    .foregroundStyle(AppTheme.primaryAccent)
                                Text("基础代谢 \(Int(previewBudget.bmrKcal)) · 日常消耗 \(Int(previewBudget.baseTdeeKcal)) · 目标调整 \(formattedDelta(previewBudget.goalDeltaKcal))")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            .frame(maxWidth: .infinity)
                            .glassCard()
                        } else {
                            Text("未满 18 岁时仅记录摄入量，不显示成人热量目标。")
                                .font(.footnote).foregroundStyle(.secondary)
                        }

                        VStack(alignment: .leading, spacing: 14) {
                            Text("身体信息")
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)

                            Picker("性别", selection: $draftProfile.sex) {
                                ForEach(BiologicalSex.allCases) { sex in
                                    Text(sex.displayName).tag(sex)
                                }
                            }
                            .pickerStyle(.segmented)

                            Stepper("年龄：\(draftProfile.age) 岁", value: $draftProfile.age, in: 14...90)
                                .foregroundStyle(AppTheme.textPrimary)

                            Stepper("身高：\(Int(draftProfile.heightCm)) cm", value: $draftProfile.heightCm, in: 130...220, step: 1)
                                .foregroundStyle(AppTheme.textPrimary)

                            Stepper("体重：\(String(format: "%.1f", draftProfile.weightKg)) kg", value: $draftProfile.weightKg, in: 30...200, step: 0.5)
                                .foregroundStyle(AppTheme.textPrimary)

                            VStack(alignment: .leading, spacing: 6) {
                                Text("日常活动水平（不含当日专项训练）")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textSecondary)
                                Picker("活动水平", selection: $draftProfile.activityLevel) {
                                    ForEach(ActivityLevel.allCases) { level in
                                        Text(level.displayName).tag(level)
                                    }
                                }
                                .pickerStyle(.menu)
                                .tint(AppTheme.workingBlue)
                            }
                        }
                        .glassCard()

                        if draftProfile.age >= 18 {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("目标模式")
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.textPrimary)

                                Picker("目标模式", selection: Binding(
                                    get: { draftProfile.dietGoal },
                                    set: { newGoal in
                                        draftProfile.dietGoal = newGoal
                                        draftProfile.customDeltaKcal = nil
                                    }
                                )) {
                                    ForEach(DietGoalMode.allCases) { goal in
                                        Text(goal.displayName).tag(goal)
                                    }
                                }
                                .pickerStyle(.segmented)

                                Stepper(
                                    "热量盈余/缺口：\(formattedDelta(draftProfile.effectiveDeltaKcal)) kcal",
                                    value: Binding(
                                        get: { draftProfile.effectiveDeltaKcal },
                                        set: { draftProfile.customDeltaKcal = $0 }
                                    ),
                                    in: -800...800,
                                    step: 50
                                )
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(AppTheme.textPrimary)

                                Text("有苹果健康活动数据时，仅补入超过日常活动估算的部分。无数据时按已完成训练估算。目标仅供成年人参考。")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            .glassCard()
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("身体档案与热量目标")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") {
                        draftProfile.confirmed = true
                        profile = draftProfile
                        profile.save()
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(AppTheme.primaryAccent)
                }
            }
        }
    }

    private func formattedDelta(_ delta: Int) -> String {
        delta > 0 ? "+\(delta)" : "\(delta)"
    }
}
