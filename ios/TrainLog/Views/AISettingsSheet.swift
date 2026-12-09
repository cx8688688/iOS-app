import SwiftUI

struct AISettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var aiConfig: AIConfigurationStore

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("AI 引擎模式")
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)

                            ForEach(AIEngineMode.allCases) { mode in
                                Button {
                                    aiConfig.engineMode = mode
                                } label: {
                                    HStack {
                                        Text(mode.displayName)
                                            .foregroundStyle(AppTheme.textPrimary)
                                        Spacer()
                                        Image(systemName: aiConfig.engineMode == mode ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(aiConfig.engineMode == mode ? AppTheme.primaryAccent : AppTheme.textTertiary)
                                    }
                                    .padding(.vertical, 6)
                                }
                                .buttonStyle(.plain)
                            }

                            if aiConfig.engineMode == .localOnDevice {
                                Text("已预留端侧本地模型接口，国行 iPhone 端侧能力开放后可直接启用；当前请使用云端 API 模式。")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.warmupAmber)
                            }
                        }
                        .glassCard()

                        if aiConfig.engineMode == .cloudAPI {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("服务商预设（OpenAI 兼容协议）")
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.textPrimary)

                                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                                    ForEach(AIProviderPreset.allCases) { preset in
                                        Button {
                                            aiConfig.applyPreset(preset)
                                        } label: {
                                            Text(preset.displayName)
                                                .font(.caption.weight(.semibold))
                                                .frame(maxWidth: .infinity)
                                                .padding(.vertical, 9)
                                                .background(aiConfig.preset == preset ? AppTheme.primaryAccent.opacity(0.22) : AppTheme.elevatedSurface)
                                                .foregroundStyle(aiConfig.preset == preset ? AppTheme.primaryAccent : AppTheme.textPrimary)
                                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                        .stroke(aiConfig.preset == preset ? AppTheme.primaryAccent : AppTheme.cardBorder, lineWidth: 1)
                                                )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                            .glassCard()

                            VStack(alignment: .leading, spacing: 12) {
                                fieldLabel("API 地址（Base URL）")
                                TextField("https://api.siliconflow.cn/v1", text: $aiConfig.baseURL)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .padding(10)
                                    .background(AppTheme.elevatedSurface)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                HStack {
                                    fieldLabel("API Key（仅存系统 Keychain）")
                                    Spacer()
                                    if !aiConfig.apiKey.isEmpty {
                                        Button("清空") {
                                            aiConfig.apiKey = ""
                                        }
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.failureRed)
                                    }
                                }
                                SecureField("sk-...", text: $aiConfig.apiKey)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .padding(10)
                                    .background(AppTheme.elevatedSurface)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                fieldLabel("文本模型 ID（训练整理 & 文字估热量）")
                                TextField("如 Qwen/Qwen2.5-7B-Instruct 或 qwen-plus", text: $aiConfig.textModel)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .padding(10)
                                    .background(AppTheme.elevatedSurface)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                fieldLabel("视觉模型 ID（可选，用于拍照识热量）")
                                TextField("如 Qwen/Qwen2.5-VL-72B-Instruct 或 gpt-4o-mini", text: $aiConfig.visionModel)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .padding(10)
                                    .background(AppTheme.elevatedSurface)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .glassCard()
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("AI 引擎设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundStyle(AppTheme.primaryAccent)
                }
            }
        }
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(AppTheme.textSecondary)
    }
}
