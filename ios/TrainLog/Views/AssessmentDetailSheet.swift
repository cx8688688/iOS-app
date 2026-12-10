import SwiftUI

struct AssessmentDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var healthKit: HealthKitService
    @EnvironmentObject private var aiConfig: AIConfigurationStore

    let assessment: PersonalAssessment
    let budget: DailyCalorieBudget
    let profile: BodyProfile

    @State private var aiAdvice: String?
    @State private var isLoadingAI = false
    @State private var aiError: String?

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        VStack(spacing: 8) {
                            Text("今日恢复与状态评分")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                            Text("\(assessment.score)")
                                .font(.system(size: 46, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(scoreColor)
                            Text("\(assessment.level.rawValue) · \(assessment.headline)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .glassCard()

                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("苹果健康数据依据")
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                                if healthKit.isAvailable {
                                    Button(healthKit.isAuthorized ? "刷新数据" : "连接苹果健康") {
                                        Task {
                                            if healthKit.isAuthorized {
                                                await healthKit.refreshAllMetrics(for: Date())
                                            } else {
                                                await healthKit.requestAuthorization()
                                            }
                                        }
                                    }
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.workingBlue)
                                }
                            }

                            ForEach(assessment.highlights, id: \.self) { item in
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(AppTheme.workingBlue)
                                        .frame(width: 6, height: 6)
                                    Text(item)
                                        .font(.subheadline)
                                        .foregroundStyle(AppTheme.textSecondary)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassCard()

                        VStack(alignment: .leading, spacing: 10) {
                            Text("今日训练建议")
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)
                            Text(assessment.trainingAdvice)
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textSecondary)

                            Divider().overlay(AppTheme.cardBorder)

                            Text("今日饮食建议")
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)
                            Text(assessment.dietAdvice)
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassCard()

                        VStack(alignment: .leading, spacing: 10) {
                            Button {
                                Task { await fetchAIAdvice() }
                            } label: {
                                HStack {
                                    if isLoadingAI {
                                        ProgressView().tint(.white)
                                    } else {
                                        Image(systemName: "sparkles")
                                    }
                                    Text(isLoadingAI ? "AI 教练分析中..." : "获取 AI 深度个性化建议")
                                }
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(AppTheme.workingBlue)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .disabled(isLoadingAI)
                            .buttonStyle(.plain)

                            if let aiError {
                                Text(aiError)
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.failureRed)
                            }

                            if let aiAdvice {
                                Text(aiAdvice)
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(AppTheme.elevatedSurface)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }
                        .glassCard()
                    }
                    .padding()
                }
            }
            .navigationTitle("个性化状态评估")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundStyle(AppTheme.primaryAccent)
                }
            }
        }
    }

    private var scoreColor: Color {
        switch assessment.level {
        case .optimal: return AppTheme.primaryAccent
        case .steady: return AppTheme.workingBlue
        case .fatigued: return AppTheme.warmupAmber
        }
    }

    @MainActor
    private func fetchAIAdvice() async {
        aiError = nil
        isLoadingAI = true
        defer { isLoadingAI = false }

        let context = PersonalAssessmentEngine.buildPromptContext(
            assessment: assessment,
            health: healthKit.snapshot,
            budget: budget,
            profile: profile
        )
        do {
            aiAdvice = try await aiConfig.makeProvider().generatePersonalAdvice(context: context)
        } catch {
            aiError = error.localizedDescription
        }
    }
}
