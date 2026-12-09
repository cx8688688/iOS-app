import SwiftUI

struct AudioSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var audioCueService: AudioCueService

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Image(systemName: audioCueService.isHeadphonesConnected ? "airpodspro" : "speaker.wave.2")
                                    .foregroundStyle(audioCueService.isHeadphonesConnected ? AppTheme.primaryAccent : AppTheme.textSecondary)
                                Text(audioCueService.isHeadphonesConnected ? "已检测到耳机连接" : "当前未检测到蓝牙/有线耳机")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                            }

                            Text("播报时将自动压低背景音乐音量，播报结束后恢复原音量。")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        .glassCard()

                        VStack(alignment: .leading, spacing: 12) {
                            Text("组间休息播报模式")
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)

                            ForEach(AudioCueMode.allCases) { option in
                                Button {
                                    audioCueService.mode = option
                                } label: {
                                    HStack {
                                        Text(option.displayName)
                                            .foregroundStyle(AppTheme.textPrimary)
                                        Spacer()
                                        Image(systemName: audioCueService.mode == option ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(audioCueService.mode == option ? AppTheme.primaryAccent : AppTheme.textTertiary)
                                    }
                                    .padding(.vertical, 6)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .glassCard()

                        VStack(spacing: 12) {
                            Toggle(isOn: $audioCueService.fiveSecondWarningEnabled) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("倒计时剩 5 秒提醒")
                                        .foregroundStyle(AppTheme.textPrimary)
                                    Text("提前提示“还有 5 秒”，方便做好起杠准备")
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.textSecondary)
                                }
                            }
                            .tint(AppTheme.primaryAccent)
                        }
                        .glassCard()

                        Button {
                            let sample = NextSetInfo(
                                exerciseName: "杠铃平板卧推",
                                setType: .working,
                                weightKg: 60,
                                reps: 8
                            )
                            audioCueService.speak(AudioCueService.formatNextSetAnnouncement(sample))
                        } label: {
                            Label("试听播报效果", systemImage: "waveform")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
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
                    .padding()
                }
            }
            .navigationTitle("AirPods 播报设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundStyle(AppTheme.primaryAccent)
                }
            }
        }
    }
}
