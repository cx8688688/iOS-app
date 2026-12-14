import SwiftUI

struct AISettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var aiConfig: AIConfigurationStore
    @State private var draft = AISettings()
    @State private var newKey = ""
    @State private var hasSavedKey = false
    @State private var deleteKey = false
    @State private var confirmDelete = false
    @State private var confirmDeleteLegacy = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("AI 引擎", selection: $draft.engineMode) {
                        ForEach(AIEngineMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    if draft.engineMode == .localOnDevice {
                        Text("此版本暂未接入端侧模型。手动记录和本机健康分析仍可使用。")
                            .font(.footnote)
                    }
                }

                if draft.engineMode == .cloudAPI {
                    Section("服务商") {
                        Picker("预设", selection: Binding(
                            get: { draft.preset },
                            set: { draft.applyPreset($0) }
                        )) {
                            ForEach(AIProviderPreset.allCases) { preset in
                                Text(preset.displayName).tag(preset)
                            }
                        }
                        TextField("HTTPS 接口地址", text: $draft.baseURL)
                            .keyboardType(.URL)
                            .accessibilityLabel("API 地址")
                        if let endpoint = draft.endpoint {
                            Text("实际请求地址\n\(endpoint.url.absoluteString)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        } else {
                            Text("请填写 HTTPS 地址，不含密钥、查询参数或片段。")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.failureRed)
                        }
                    }

                    Section {
                        SecureField(hasSavedKey ? "已有密钥，留空保持不变" : "填写 API Key", text: $newKey)
                            .accessibilityLabel("API Key")
                            .onChange(of: newKey) { _, key in
                                if !key.isEmpty { deleteKey = false }
                            }
                        if hasSavedKey {
                            if deleteKey {
                                Button("保存时将删除此地址的密钥，点此撤销") { deleteKey = false }
                            } else {
                                Button("移除此地址的密钥", role: .destructive) { confirmDelete = true }
                            }
                        }
                        if aiConfig.hasLegacyKey {
                            Text("检测到旧版未绑定地址的密钥。为避免误发，请为当前地址重新填写。旧密钥未自动启用。")
                                .font(.footnote)
                            Button("删除旧版未绑定密钥", role: .destructive) { confirmDeleteLegacy = true }
                        }
                    } header: {
                        Text("系统钥匙串")
                    } footer: {
                        Text("每个接口单独保存密钥。更换地址将清空尚未保存的密钥。")
                    }

                    Section {
                        TextField("文本模型 ID", text: $draft.textModel)
                        TextField("视觉模型 ID（可选）", text: $draft.visionModel)
                    } header: {
                        Text("模型")
                    } footer: {
                        Text("请按服务商实际开放的模型填写。图片需使用视觉模型。苹果健康数据只在本机分析。")
                    }
                }

                if let message = errorMessage ?? aiConfig.keyAccessError {
                    Text(message).foregroundStyle(AppTheme.failureRed)
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .navigationTitle("AI 引擎设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        do {
                            try aiConfig.save(draft, newKey: newKey.isEmpty ? nil : newKey, deleteKey: deleteKey)
                            dismiss()
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }
                    .disabled(draft.engineMode == .cloudAPI && draft.endpoint == nil)
                }
            }
            .onAppear {
                aiConfig.refreshKeyStatus()
                draft = aiConfig.settings
                hasSavedKey = aiConfig.hasKey
            }
            .onChange(of: draft.baseURL) { _, _ in
                newKey = ""
                deleteKey = false
                hasSavedKey = false
                errorMessage = nil
                do {
                    hasSavedKey = try aiConfig.hasSavedKey(for: draft)
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
            .alert("移除此接口的密钥？", isPresented: $confirmDelete) {
                Button("保存时移除", role: .destructive) {
                    newKey = ""
                    deleteKey = true
                }
                Button("取消", role: .cancel) {}
            }
            .alert("立即删除旧版未绑定密钥？", isPresented: $confirmDeleteLegacy) {
                Button("删除", role: .destructive) {
                    do { try aiConfig.deleteLegacyKey() }
                    catch { errorMessage = error.localizedDescription }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("删除后无法恢复，不会影响已绑定地址的新密钥。")
            }
        }
    }
}
