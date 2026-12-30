import SwiftData
import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var watchSync: WatchSyncManager
    @EnvironmentObject private var audioCue: AudioCueService
    @EnvironmentObject private var aiConfig: AIConfigurationStore
    @EnvironmentObject private var healthKit: HealthKitService

    @Query(sort: \WorkoutTemplate.updatedAt, order: .reverse) private var templates: [WorkoutTemplate]

    @State private var profile = BodyProfile.load()
    @State private var showBodyProfile = false
    @State private var showWeightLossSheet = false
    @State private var showAudioSettings = false
    @State private var showAISettings = false
    @State private var showSyncFeedback = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background

                ScrollView {
                    VStack(spacing: 16) {
                        VStack(spacing: 8) {
                            Image(systemName: "figure.strengthtraining.traditional")
                                .font(.title)
                                .foregroundStyle(AppTheme.textPrimary)
                                .frame(width: 72, height: 72)
                                .liquidGlassCapsule(tint: AppTheme.sunshineYellow.opacity(0.45))

                            Text("我的训练空间")
                                .font(.title3.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)

                            Text(profile.hasProfile ? "\(profile.sex.displayName) · \(Int(profile.heightCm))cm · \(String(format: "%.1f", profile.weightKg))kg" : "请先填写身体档案")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                        .staggeredEntrance(0)

                        VStack(spacing: 0) {
                            settingsRow(icon: "person.text.rectangle", iconColor: AppTheme.workingBlue, title: "身体档案与热量目标", trailing: profile.showsCalorieTarget ? profile.dietGoal.displayName : "设置") {
                                showBodyProfile = true
                            }
                            Divider().padding(.leading, 48)
                            settingsRow(icon: "flame.fill", iconColor: AppTheme.warmupAmber, title: "减肥专属方案向导", trailing: "定制练吃") {
                                showWeightLossSheet = true
                            }
                        }
                        .glassCard(padding: 6)
                        .staggeredEntrance(1)

                        VStack(spacing: 0) {
                            settingsRow(
                                icon: "applewatch",
                                iconColor: AppTheme.textPrimary,
                                title: "Apple Watch",
                                trailing: watchSync.isPaired ? (watchSync.isReachable ? "● 已连接" : "已配对") : "点此同步模板",
                                trailingColor: watchSync.isReachable ? AppTheme.primaryAccent : AppTheme.textSecondary
                            ) {
                                watchSync.syncTemplates(templates)
                                showSyncFeedback = true
                            }
                            Divider().padding(.leading, 48)
                            settingsRow(
                                icon: "airpodspro",
                                iconColor: AppTheme.textPrimary,
                                title: "AirPods 语音播报",
                                trailing: audioCue.mode == .off ? "已关闭" : "已开启"
                            ) {
                                showAudioSettings = true
                            }
                        }
                        .glassCard(padding: 6)
                        .staggeredEntrance(2)

                        if showSyncFeedback {
                            Text(watchSync.syncStatus)
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }

                        VStack(spacing: 0) {
                            settingsRow(
                                icon: "sparkles",
                                iconColor: AppTheme.dropsetPurple,
                                title: "AI 引擎与视觉模型",
                                trailing: aiConfig.settings.engineMode == .localOnDevice ? "Apple 智能" :
                                    (aiConfig.isCloudConfigured ? aiConfig.settings.preset.displayName : "未配置")
                            ) {
                                showAISettings = true
                            }
                            .accessibilityIdentifier("profile.ai")
                            Divider().padding(.leading, 48)
                            settingsRow(
                                icon: "heart.fill",
                                iconColor: AppTheme.failureRed,
                                title: "苹果健康（HealthKit）",
                                trailing: healthKit.isRefreshing ? "刷新中" : (healthKit.hasRequestedAccess ? "刷新" : "点击授权"),
                                trailingColor: healthKit.snapshot.hasData ? AppTheme.primaryAccent : AppTheme.workingBlue
                            ) {
                                Task { await healthKit.connectOrRefresh() }
                            }
                            if let message = healthKit.statusMessage {
                                Text(verbatim: message)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 12)
                                    .padding(.bottom, 8)
                            }
                        }
                        .glassCard(padding: 6)
                        .staggeredEntrance(3)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle("自己")
            .onAppear {
                profile = BodyProfile.load()
            }
            .sheet(isPresented: $showBodyProfile) {
                BodyProfileSheet(profile: $profile)
            }
            .sheet(isPresented: $showWeightLossSheet) {
                WeightLossPlanSheet()
                    .onDisappear { profile = BodyProfile.load() }
            }
            .sheet(isPresented: $showAudioSettings) {
                AudioSettingsSheet()
            }
            .sheet(isPresented: $showAISettings) {
                AISettingsSheet()
            }
        }
    }

    private func settingsRow(
        icon: String,
        iconColor: Color,
        title: String,
        trailing: String,
        trailingColor: Color = AppTheme.textSecondary,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.body)
                    .foregroundStyle(iconColor)
                    .frame(width: 28)

                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.textPrimary)

                Spacer()

                Text(trailing)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(trailingColor)

                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 13)
        }
        .buttonStyle(.plain)
    }
}
