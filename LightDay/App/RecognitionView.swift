import SwiftUI

private final class RefuseRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
    ) { completionHandler(nil) }
}

private extension MealRequest {
    func estimate() async throws -> MealEstimate {
        let secret = try KeychainService.read(for: endpoint.account)
        guard !secret.isEmpty else { throw InputError("请先在识别设置中保存此地址的密钥。") }
        var request = URLRequest(url: endpoint.url, timeoutInterval: 45)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(secret)", forHTTPHeaderField: "Authorization")
        request.httpBody = try body()
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.timeoutIntervalForResource = 75
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let (data, response) = try await session.data(for: request, delegate: RefuseRedirect())
        try Task.checkCancellation()
        guard let status = (response as? HTTPURLResponse)?.statusCode else {
            throw InputError("未收到有效回复，输入已保留。")
        }
        switch status {
        case 200..<300: return try MealEstimate.parse(data)
        case 300..<400: throw InputError("已阻止跳转，请填写最终接口地址。")
        case 401, 403: throw InputError("服务商拒绝请求。请在识别设置检查密钥与模型权限。")
        case 429: throw InputError("服务商暂时限流或额度不足。请稍后再试。")
        default: throw InputError("服务商返回 HTTP \(status)，请核对模型名称与接口。")
        }
    }
}

struct RecognitionView: View {
    @Environment(\.dismiss) private var dismiss
    let available: Int
    let add: (MealEstimate, String) -> Void
    @AppStorage("lightday.ai.url") private var address = ""
    @AppStorage("lightday.ai.text") private var textModel = ""
    @AppStorage("lightday.ai.vision") private var visionModel = ""
    @State private var description = ""
    @State private var photo: Data?
    @State private var preparing = false
    @State private var settings = false
    @State private var review: MealRequest?
    @State private var pending: Task<Void, Never>?
    @State private var errorText: String?
    @State private var discard = false
    private var hasInput: Bool { photo != nil || !description.isEmpty || preparing || pending != nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    AIPhotoInput(imageData: $photo, isPreparing: $preparing).card()
                    TextField("吃了什么？例如一碗牛肉面，汤剩一半", text: $description, axis: .vertical)
                        .lineLimit(3...8).card().accessibilityLabel("饮食描述")
                    if address.isEmpty {
                        Button("配置自己的识别服务") { settings = true }
                    }
                    Button { prepare() } label: {
                        Label("预览要发送的内容", systemImage: "sparkles")
                    }
                    .buttonStyle(SunnyButton())
                    .disabled(preparing || (photo == nil && description.trimmed.isEmpty))
                    Text("可只写文字。识别使用你配置的服务，可能产生费用。也可以关闭此页，直接从常用食物表添加。")
                        .font(.footnote).foregroundStyle(.secondary)
                    if let errorText { Text(verbatim: errorText).font(.footnote).foregroundStyle(.red) }
                }
                .pageSpacing().disabled(pending != nil)
                if pending != nil {
                    ProgressView("正在估算食物与份量…")
                    Button("取消请求") { pending?.cancel() }.padding()
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .background { Daylight() }
            .navigationTitle("拍照或文字估算").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("返回") { if hasInput { discard = true } else { dismiss() } }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { settings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("识别设置").disabled(pending != nil)
                }
            }
            .sheet(isPresented: $settings) { AISettingsView() }
            .interactiveDismissDisabled(hasInput)
            .alert("放弃这次估算？", isPresented: $discard) {
                Button("放弃", role: .destructive) {
                    pending?.cancel()
                    dismiss()
                }
                Button("继续编辑", role: .cancel) {}
            } message: {
                Text("将清除本次照片和描述。已经发给服务商的内容无法撤回。")
            }
            .sheet(isPresented: Binding(get: { review != nil }, set: { if !$0 { review = nil } })) {
                if let review {
                    NavigationStack {
                        Form {
                            Section("发送到") {
                                Text(verbatim: review.endpoint.url.absoluteString).textSelection(.enabled)
                                Text(verbatim: review.model)
                            }
                            Section("本次发送内容") {
                                if let data = review.photo, let image = UIImage(data: data) {
                                    Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 260)
                                        .accessibilityLabel("将要发送的照片")
                                }
                                if !review.text.isEmpty { Text(verbatim: review.text) }
                            }
                            Section {
                                Button("确认发送") { send(review) }.buttonStyle(SunnyButton())
                            } footer: {
                                Text("仅附加食物估算指令，不附加身体档案、活动能量和历史记录。照片和描述将由上述第三方处理。请先检查隐私信息。")
                            }
                        }
                        .navigationTitle("发送前确认").navigationBarTitleDisplayMode(.inline)
                        .toolbar { SheetHeader(title: "取消") }
                    }
                }
            }
        }
        .onDisappear { pending?.cancel() }
    }

    private func prepare() {
        errorText = nil
        let model = photo == nil ? textModel : visionModel
        guard !model.isEmpty, let endpoint = try? AIEndpoint(address) else {
            errorText = photo == nil ? "请在识别设置中填写文本模型和接口。" : "请在识别设置中填写视觉模型和接口。"
            settings = true
            return
        }
        guard description.count <= 2000 else { errorText = "请将描述缩短至 2000 字以内。"; return }
        review = MealRequest(text: description, photo: photo, model: model, endpoint: endpoint)
    }

    private func send(_ request: MealRequest) {
        guard pending == nil, request == review else { return }
        review = nil
        pending = Task { @MainActor in
            defer { pending = nil }
            do {
                try Task.checkCancellation()
                let result = try await request.estimate()
                try Task.checkCancellation()
                guard result.foods.count <= available else {
                    errorText = "本次识别出 \(result.foods.count) 项，这餐还可以添加 \(available) 项。请减少食物后重试。"
                    return
                }
                add(result, request.text.isEmpty ? "照片估算（原图未保留）" : request.text)
                dismiss()
            } catch {
                if !Task.isCancelled {
                    if let failure = error as? InputError { errorText = failure.message }
                    else if let failure = error as? KeychainService.AccessError { errorText = failure.localizedDescription }
                    else { errorText = "请求未完成，输入已保留。请检查网络或稍后重试。" }
                }
            }
        }
    }
}

struct AISettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lightday.ai.url") private var url = ""
    @AppStorage("lightday.ai.text") private var textModel = ""
    @AppStorage("lightday.ai.vision") private var visionModel = ""
    @State private var address = ""
    @State private var text = ""
    @State private var vision = ""
    @State private var secret = ""
    @State private var hasKey = false
    @State private var confirmRemove = false
    @State private var problem: String?
    private var endpoint: AIEndpoint? { try? AIEndpoint(address) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("https://…/v1", text: $address).keyboardType(.URL).accessibilityLabel("服务地址")
                    if let endpoint {
                        Text(endpoint.url.absoluteString).font(.footnote).textSelection(.enabled)
                    } else if !address.isEmpty {
                        Text("请输入 HTTPS 地址，不要附带密钥、查询参数或账号。").foregroundStyle(.red)
                    }
                } header: { Text("兼容 Chat Completions 的接口") }
                footer: { Text("请使用可信服务。每次发送前都会显示服务地址、模型和内容。") }
                Section {
                    TextField("文本模型 ID", text: $text)
                    TextField("视觉模型 ID", text: $vision)
                } footer: { Text("按需填写。用照片估算需要支持图片输入的模型。") }
                Section {
                    SecureField(hasKey ? "已保存，留空保留" : "API Key", text: $secret)
                        .accessibilityLabel("API Key")
                        .disabled(endpoint == nil)
                    if hasKey {
                        Button("删除该地址的密钥", role: .destructive) { confirmRemove = true }
                    }
                } header: { Text("系统钥匙串") }
                footer: { Text("密钥按实际地址分别保存，仅在本机解锁时读取。改地址会清空未保存的密钥。可随时返回原地址删除。") }
            }
            .autocorrectionDisabled().textInputAutocapitalization(.never)
            .navigationTitle("识别设置").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetHeader(title: "取消")
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(endpoint == nil || (text.trimmed.isEmpty && vision.trimmed.isEmpty))
                }
            }
            .onAppear { address = url; text = textModel; vision = visionModel; refresh() }
            .onChange(of: address) { _, _ in secret = ""; refresh() }
            .alert("立即删除该地址的密钥？", isPresented: $confirmRemove) {
                Button("删除", role: .destructive) {
                    guard let endpoint else { return }
                    do {
                        try KeychainService.save("", for: endpoint.account)
                        secret = ""
                        refresh()
                    } catch { problem = error.localizedDescription }
                }
                Button("取消", role: .cancel) {}
            }
            .savingError($problem)
        }
    }

    private func refresh() {
        hasKey = false
        guard let endpoint else { return }
        do { hasKey = try !KeychainService.read(for: endpoint.account).isEmpty }
        catch { problem = error.localizedDescription }
    }

    private func save() {
        guard let endpoint else { return }
        do {
            guard !secret.trimmed.contains(where: \.isWhitespace), text.trimmed.count <= 160,
                  vision.trimmed.count <= 160 else { throw InputError("请检查模型名称和密钥格式。") }
            if !secret.trimmed.isEmpty { try KeychainService.save(secret.trimmed, for: endpoint.account) }
            guard try !KeychainService.read(for: endpoint.account).isEmpty else {
                throw InputError("请为这个地址填写密钥。")
            }
            url = address.trimmed
            textModel = text.trimmed
            visionModel = vision.trimmed
            dismiss()
        } catch { problem = error.localizedDescription }
    }
}
