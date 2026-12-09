import SwiftData
import SwiftUI

struct HomeWorkoutView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WorkoutTemplate.updatedAt, order: .reverse) private var templates: [WorkoutTemplate]
    @Query(
        filter: #Predicate<WorkoutSession> { $0.statusRaw == "inProgress" },
        sort: \WorkoutSession.startedAt,
        order: .reverse
    ) private var inProgressSessions: [WorkoutSession]

    let onOpenSession: (WorkoutSession) -> Void
    let onSwitchToTemplates: () -> Void

    @State private var showAudioSettings = false
    @State private var showAISettings = false
    @State private var showAIWorkoutLog = false
    @State private var pendingTemplateToStart: WorkoutTemplate?
    @State private var showConflictAlert = false

    private var activeInProgressSession: WorkoutSession? {
        inProgressSessions.first
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        if let current = activeInProgressSession {
                            inProgressBanner(current)
                        }

                        quickBlankStartCard

                        aiQuickLogCard

                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("从模板开练")
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                                Button("管理模板") {
                                    onSwitchToTemplates()
                                }
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.workingBlue)
                            }

                            if templates.isEmpty {
                                emptyTemplatesCard
                            } else {
                                ForEach(templates) { template in
                                    templateQuickCard(template)
                                }
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("训练随手记")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 14) {
                        Button {
                            showAISettings = true
                        } label: {
                            Image(systemName: "sparkles")
                                .foregroundStyle(AppTheme.workingBlue)
                        }
                        .accessibilityLabel("AI 引擎设置")

                        Button {
                            showAudioSettings = true
                        } label: {
                            Image(systemName: "airpodspro")
                                .foregroundStyle(AppTheme.primaryAccent)
                        }
                        .accessibilityLabel("AirPods 播报设置")
                    }
                }
            }
            .sheet(isPresented: $showAudioSettings) {
                AudioSettingsSheet()
            }
            .sheet(isPresented: $showAISettings) {
                AISettingsSheet()
            }
            .sheet(isPresented: $showAIWorkoutLog) {
                AIWorkoutLogSheet()
            }
            .alert("已有进行中的训练", isPresented: $showConflictAlert) {
                Button("继续当前训练") {
                    if let current = activeInProgressSession {
                        onOpenSession(current)
                    }
                    pendingTemplateToStart = nil
                }
                Button("取消", role: .cancel) {
                    pendingTemplateToStart = nil
                }
            } message: {
                Text("当前一次训练尚未结束，请先继续或结束当前训练，再开启新的训练。")
            }
        }
    }

    private func inProgressBanner(_ session: WorkoutSession) -> some View {
        let stats = WorkoutEngine.calculateStats(for: session)
        return Button {
            onOpenSession(session)
        } label: {
            HStack(spacing: 12) {
                Circle()
                    .fill(AppTheme.primaryAccent)
                    .frame(width: 10, height: 10)

                VStack(alignment: .leading, spacing: 4) {
                    Text("训练进行中 · \(session.title)")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("已完成 \(stats.completedWorkingSets) 正式组 · \(stats.completedWarmupSets) 热身组")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer()

                Text("继续")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(AppTheme.primaryAccent)
                    .clipShape(Capsule())
            }
            .glassCard()
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                    .stroke(AppTheme.primaryAccent.opacity(0.45), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var quickBlankStartCard: some View {
        Button {
            if activeInProgressSession != nil {
                showConflictAlert = true
                return
            }
            let session = WorkoutEngine.createBlankSession()
            modelContext.insert(session)
            try? modelContext.save()
            onOpenSession(session)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("空白自由开练")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("不绑模板，边练边加动作与热身/正式组")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .foregroundStyle(AppTheme.primaryAccent)
            }
            .glassCard()
        }
        .buttonStyle(.plain)
    }

    private var aiQuickLogCard: some View {
        Button {
            showAIWorkoutLog = true
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("AI 随手记训练")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("文字或听写练完内容，AI 自动拆分热身/正式组供确认")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                Image(systemName: "sparkles")
                    .font(.title2)
                    .foregroundStyle(AppTheme.workingBlue)
            }
            .glassCard()
        }
        .buttonStyle(.plain)
    }

    private var emptyTemplatesCard: some View {
        VStack(spacing: 12) {
            Text("还没有训练模板")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)
            Text("你可以载入包含热身组与正式组的示例模板，或去模板页自定义。")
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                Button("载入推/拉示例模板") {
                    for sample in WorkoutEngine.sampleTemplates() {
                        modelContext.insert(sample)
                    }
                    try? modelContext.save()
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.black)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(AppTheme.primaryAccent)
                .clipShape(Capsule())

                Button("新建模板") {
                    onSwitchToTemplates()
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(AppTheme.elevatedSurface)
                .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity)
        .glassCard()
    }

    private func templateQuickCard(_ template: WorkoutTemplate) -> some View {
        let warmupCount = template.exercises.flatMap(\.sets).filter { $0.type == .warmup }.count
        let workingCount = template.exercises.flatMap(\.sets).filter { $0.type != .warmup }.count

        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(template.name)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                HStack(spacing: 10) {
                    Text("\(template.exercises.count) 动作")
                    Text("正式 \(workingCount) 组")
                        .foregroundStyle(AppTheme.workingBlue)
                    if warmupCount > 0 {
                        Text("热身 \(warmupCount) 组")
                            .foregroundStyle(AppTheme.warmupAmber)
                    }
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer()

            Button {
                if activeInProgressSession != nil {
                    pendingTemplateToStart = template
                    showConflictAlert = true
                    return
                }
                let session = WorkoutEngine.startSession(from: template)
                modelContext.insert(session)
                try? modelContext.save()
                onOpenSession(session)
            } label: {
                Text("开练")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(AppTheme.primaryAccent)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .glassCard()
    }
}
