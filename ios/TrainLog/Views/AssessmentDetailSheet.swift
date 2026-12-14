import SwiftData
import SwiftUI

struct AssessmentDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var healthKit: HealthKitService
    @Query(filter: #Predicate<WorkoutSession> { $0.statusRaw == "completed" })
    private var sessions: [WorkoutSession]
    @Query private var meals: [MealEntry]
    let profile: BodyProfile
    @State private var question = ""
    @State private var aiAdvice: String?
    @State private var isLoadingAI = false
    @State private var aiError: String?

    private var assessment: PersonalAssessment {
        let budget = NutritionCalculator.budget(
            on: Date(), profile: profile, sessions: sessions, meals: meals,
            healthKitActiveBurn: healthKit.todayActiveBurnKcal
        )
        return PersonalAssessmentEngine.evaluate(
            health: healthKit.snapshot,
            weeklyWorkoutCount: MuscleRecoveryEngine.summarizeCurrentWeek(sessions: sessions).weeklySessionCount,
            budget: budget, profile: profile
        )
    }

    var body: some View {
        let report = assessment
        NavigationStack {
            ZStack {
                AppTheme.background
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(spacing: 8) {
                            Label("本机评估", systemImage: "lock.fill")
                                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            if let score = report.score {
                                Text("\(score)")
                                    .font(.system(size: 46, weight: .bold, design: .rounded).monospacedDigit())
                            }
                            Text(report.headline)
                                .font(.headline).multilineTextAlignment(.center)
                            Text("仅供训练记录参考，不能用于判断疾病或运动安全。")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .glassCard()

                        VStack(alignment: .leading, spacing: 12) {
                            Text("苹果健康与本周训练").font(.headline)
                            ForEach(report.highlights, id: \.self) { text in
                                Text(verbatim: text).font(.subheadline)
                            }
                            if let last = healthKit.lastRefresh {
                                Text("上次刷新 \(last.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            if let message = healthKit.statusMessage {
                                Text(verbatim: message).font(.footnote).foregroundStyle(.secondary)
                            }
                            if healthKit.isAvailable {
                                Button {
                                    Task { await healthKit.connectOrRefresh() }
                                } label: {
                                    Label(
                                        healthKit.isRefreshing ? "正在读取…" : (healthKit.hasRequestedAccess ? "刷新数据" : "连接苹果健康"),
                                        systemImage: "heart.fill"
                                    )
                                }
                                .disabled(healthKit.isRefreshing)
                                .buttonStyle(.bordered)
                            }
                            DisclosureGroup("如何计算") {
                                Text("昨夜睡眠统计昨日 18 时至今日中午已记录的睡眠区间，重叠时段只算一次。均值只计入有记录的日期。本地参考分以 80 为起点，按睡眠时长和本周训练次数调整。静息心率和个人均值仅作对照。")
                                    .font(.footnote).foregroundStyle(.secondary)
                                    .padding(.top, 6)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassCard()

                        VStack(alignment: .leading, spacing: 8) {
                            Text("训练参考").font(.headline)
                            Text(report.trainingAdvice).font(.subheadline)
                            Divider()
                            Text("饮食记录").font(.headline)
                            Text(report.dietAdvice).font(.subheadline)
                        }
                        .glassCard()

                        VStack(alignment: .leading, spacing: 12) {
                            Text("单独向 AI 提问").font(.headline)
                            Text("只发送你在下方填写的文字。上方健康数据、评分和热量预算保留在本机。")
                                .font(.footnote).foregroundStyle(.secondary)
                            TextField("例如，明天只有半小时，如何安排训练？", text: $question, axis: .vertical)
                                .lineLimit(2...5)
                                .textFieldStyle(.roundedBorder)
                                .disabled(isLoadingAI)
                                .onChange(of: question) { _, _ in
                                    aiAdvice = nil
                                    aiError = nil
                                }
                            AIRequestButton(
                                title: "预览并提问", userText: question,
                                isLoading: $isLoadingAI, errorMessage: $aiError
                            ) { provider in
                                aiAdvice = try await provider.generatePersonalAdvice(text: question)
                            }
                            if let aiError {
                                Text(verbatim: aiError).font(.caption).foregroundStyle(AppTheme.failureRed)
                            }
                            if let aiAdvice {
                                Text(verbatim: aiAdvice).font(.subheadline).textSelection(.enabled)
                            }
                        }
                        .glassCard()
                    }
                    .padding()
                }
            }
            .navigationTitle("今日状态")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } }
            }
        }
    }
}
