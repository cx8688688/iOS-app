import SwiftUI

struct RecognitionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    let available: Int
    let destination: String
    let add: (MealEstimate, String) -> Void
    @AppStorage("lightday.ai.url") private var address = ""
    @AppStorage("lightday.ai.text") private var textModel = ""
    @AppStorage("lightday.ai.vision") private var visionModel = ""
    @AppStorage("lightday.ai.method") private var lastMethod = ""
    @State private var description = ""
    @State private var photo: Data?
    @State private var preparing = false
    @State private var settings = false
    @State private var browsing = false
    @State private var review: MealRequest?
    @State private var pending: Task<Void, Never>?
    @State private var startedAt: Date?
    @State private var errorText: String?
    @State private var discard = false
    @State private var support = AppleMealService.check()
    @State private var cloud = false
    @State private var opened = false
    @State private var feedbackSuccess = 0
    @State private var feedbackError = 0
    @State private var feedbackSelect = 0
    @FocusState private var typing: Bool

    private static let quickPhrases = [
        "鸡蛋 100 克",
        "鸡胸肉 150 克",
        "一碗番茄鸡蛋面，加一个荷包蛋",
        "美式咖啡 1 杯，全麦三明治 1 份"
    ]

    private var engineBadge: (label: String, icon: String, color: Color) {
        if cloud {
            let ready = api.endpoint != nil && !api.model(for: input).isEmpty
            return (ready ? (api.endpoint?.url.host ?? "云端 API") : "待配置 API",
                    "network", ready ? Palette.sky : .secondary)
        }
        if library != nil {
            return ("食物表 · 极速换算", "scalemass", Palette.mint)
        }
        if support.supports(photo: photo != nil) {
            return ("Apple 智能 · 本机", "sparkles", Palette.mint)
        }
        return ("本机查表", "iphone", .secondary)
    }

    private var api: MealAPISettings {
        MealAPISettings(address: address, textModel: textModel, visionModel: visionModel)
    }

    private var hasInput: Bool { photo != nil || !description.isEmpty || preparing || pending != nil }
    private var input: MealInput { photo == nil ? .text : .photo }
    private var library: MealEstimate? {
        guard photo == nil else { return nil }
        return MealEstimate.fromLibrary(description)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 8) {
                        Label(destination, systemImage: "calendar")
                            .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                            .accessibilityIdentifier("ai.destination")
                        Spacer(minLength: 8)
                        let badge = engineBadge
                        Label(badge.label, systemImage: badge.icon)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(badge.color)
                            .lineLimit(1)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(badge.color.opacity(0.12), in: Capsule())
                    }
                    Picker("处理方式", selection: $cloud) {
                        Text("本机").tag(false)
                        Text("自己的 API").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("ai.method")
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("吃了什么？").font(.headline)
                            Spacer()
                            if !description.isEmpty {
                                Button {
                                    description = ""
                                } label: {
                                    Label("清空", systemImage: "xmark.circle.fill")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.secondary)
                                        .frame(minHeight: 36)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("ai.clear")
                            } else if photo == nil && !cloud {
                                Button("填入示例") {
                                    description = MealEstimate.gramExample
                                }
                                .font(.subheadline).frame(minHeight: 44)
                                .accessibilityIdentifier("ai.example")
                            }
                        }
                        TextField("例如熟米饭 150 克，鸡蛋 50 克", text: $description, axis: .vertical)
                            .lineLimit(2...8).focused($typing)
                            .accessibilityLabel("饮食描述").accessibilityIdentifier("ai.text")
                        if description.isEmpty && photo == nil {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(Self.quickPhrases, id: \.self) { phrase in
                                        Button {
                                            feedbackSelect += 1
                                            description = phrase
                                        } label: {
                                            Text(phrase)
                                                .font(.caption.weight(.medium))
                                                .padding(.horizontal, 12).padding(.vertical, 7)
                                                .background(Palette.input, in: Capsule())
                                                .foregroundStyle(.primary)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                        if !cloud && photo == nil {
                            Button { typing = false; browsing = true } label: {
                                Label("从食物表选名称和克数", systemImage: "magnifyingglass")
                                    .font(.subheadline).frame(minHeight: 44)
                            }
                            .disabled(preparing)
                            .accessibilityIdentifier("ai.browse")
                        }
                        Divider()
                        AIPhotoInput(imageData: $photo, isPreparing: $preparing)
                    }
                    .card()
                    if library != nil { localDetails } else if cloud { apiDetails } else { localDetails }
                }
                .pageSpacing().disabled(pending != nil)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) { actions }
            .background { Daylight() }
            .navigationTitle("智能记餐").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("返回") { if hasInput { discard = true } else { dismiss() } }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { typing = false; settings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("识别设置").accessibilityIdentifier("ai.settings").disabled(pending != nil)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") { typing = false }
                }
            }
            .sheet(isPresented: $settings, onDismiss: { support = AppleMealService.check() }) { AISettingsView() }
            .sheet(isPresented: $browsing) {
                LibraryPicker(history: []) { foods in
                    let items = foods.map { $0.name + " " + $0.portion }
                    let updated = ([description.trimmed] + items).filter { !$0.isEmpty }.joined(separator: "，")
                    guard updated.count <= 2000 else { errorText = "请将描述缩短至 2000 字以内。"; return }
                    description = updated
                }
            }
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
                if let review { confirmation(review) }
            }
        }
        .onAppear {
            guard !opened else { return }
            opened = true
            cloud = api.endpoint != nil && (lastMethod == "api" || (lastMethod.isEmpty && !support.textAvailable))
        }
        .onChange(of: phase) { _, next in if next == .active { support = AppleMealService.check() } }
        .onChange(of: api) { _, _ in cloud = true; errorText = nil }
        .onChange(of: cloud) { _, _ in
            feedbackSelect += 1
            errorText = nil
        }
        .onChange(of: description) { _, _ in errorText = nil }
        .onChange(of: photo) { _, _ in errorText = nil }
        .onDisappear { pending?.cancel() }
        .sensoryFeedback(.success, trigger: feedbackSuccess)
        .sensoryFeedback(.error, trigger: feedbackError)
        .sensoryFeedback(.selection, trigger: feedbackSelect)
    }

    @ViewBuilder private var localDetails: some View {
        if let library {
            VStack(alignment: .leading, spacing: 8) {
                Label("食物表换算 · 不联网", systemImage: "scalemass").font(.headline)
                ForEach(library.foods) { item in
                    LabeledContent(item.name + " " + item.portion, value: item.kcal.compact + " 千卡")
                        .font(.subheadline)
                }
                Divider()
                LabeledContent("合计", value: "\(Int(library.foods.reduce(0) { $0 + $1.kcal }.rounded())) 千卡")
                    .font(.subheadline.bold().monospacedDigit())
                let macros = Nutrients([Meal(day: Day(), minute: 0, type: .lunch, foods: library.foods)])
                let macroText = [
                    macros.amount(\.protein).map { "蛋白 \($0.compact)g" },
                    macros.amount(\.carbs).map { "碳水 \($0.compact)g" },
                    macros.amount(\.fat).map { "脂肪 \($0.compact)g" }
                ].compactMap { $0 }.joined(separator: " · ")
                if !macroText.isEmpty {
                    Text(verbatim: macroText)
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                Text("按可食重量换算，另加的油和调味料需单独记录。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .card()
            .accessibilityIdentifier("ai.library")
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Label(support.supports(photo: photo != nil) ? "Apple 智能 · 本机估算" : "本机记餐",
                      systemImage: "iphone").font(.headline)
                Text(support.detail)
                if !support.supports(photo: photo != nil) {
                    if photo == nil && !description.trimmed.isEmpty {
                        Text("食物或克数未完全匹配，暂未计入任何一项。").fontWeight(.medium)
                    }
                    Text(photo == nil ? "用食物名和克数也能直接换算。每项用逗号隔开，所有食物都匹配后才会显示结果。" :
                            "照片仍留在本机。你可以移除照片、改填克数，或自行选择 API。")
                    Button("重新检查模型") { support = AppleMealService.check() }
                } else {
                    Text("常用食物和明确克数优先用食物表换算。其他内容由设备端模型估算。")
                }
            }
            .font(.subheadline).foregroundStyle(.secondary).card()
        }
    }

    private var apiDetails: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("自己的 API", systemImage: "network").font(.headline)
            if let host = api.endpoint?.url.host, !api.model(for: input).isEmpty {
                Text(verbatim: host + " · " + api.model(for: input)).font(.subheadline).textSelection(.enabled)
                Text("仅在确认后发送本次输入和估算指令，服务商可能收费。")
                    .font(.footnote).foregroundStyle(.secondary)
            } else {
                Text(photo == nil ? "请配置文本模型。也可以切换到本机，直接换算食物克数。" : "照片需要支持图片输入的视觉模型。")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Button("配置或测试 API") { typing = false; settings = true }
                .accessibilityIdentifier("ai.configure")
        }
        .card()
    }

    private var actions: some View {
        VStack(spacing: 8) {
            if let errorText {
                Text(verbatim: errorText).font(.footnote).foregroundStyle(.red)
                    .accessibilityIdentifier("ai.error")
            }
            if pending != nil {
                TimelineView(.periodic(from: startedAt ?? Date(), by: 0.2)) { context in
                    let elapsed = max(0, context.date.timeIntervalSince(startedAt ?? context.date))
                    let engineTitle = cloud ? (api.endpoint?.url.host ?? "云端服务") : "Apple 智能"
                    HStack(spacing: 12) {
                        ProgressView()
                        VStack(alignment: .leading, spacing: 2) {
                            Text(cloud ? "正在请求 \(engineTitle)…" : "正在使用 \(engineTitle)分析…")
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                            Text("已耗时 \(elapsed.oneDecimal) 秒 · 完成后进入草稿核对")
                                .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                        }
                        Spacer()
                        Button("取消") { pending?.cancel() }
                            .font(.subheadline.weight(.semibold))
                    }
                    .frame(minHeight: 50)
                }
            } else {
                Button { prepare() } label: {
                    Label(library != nil ? "加入用餐草稿" : cloud ? "预览要发送的内容" : "在本机估算",
                          systemImage: library != nil ? "plus" : cloud ? "paperplane" : "sparkles")
                }
                .buttonStyle(SunnyButton()).accessibilityIdentifier("ai.start")
                .disabled(preparing || (photo == nil && description.trimmed.isEmpty) ||
                          (!cloud && library == nil && !support.supports(photo: photo != nil)))
                Text("先生成草稿，核对后再保存。也可以返回手动填写。")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 10).background(.regularMaterial)
    }

    private func confirmation(_ request: MealRequest) -> some View {
        NavigationStack {
            Form {
                Section("发送到") {
                    Text(verbatim: request.endpoint.url.absoluteString).textSelection(.enabled)
                    Text(verbatim: request.model)
                }
                Section("本次发送内容") {
                    if let data = request.photo, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 260)
                            .accessibilityLabel("将要发送的照片")
                    }
                    if !request.text.isEmpty { Text(verbatim: request.text) }
                }
                Section {
                    Button("确认发送") {
                        guard request == review else { return }
                        review = nil
                        run(request)
                    }
                    .buttonStyle(SunnyButton())
                } footer: {
                    Text("仅附加估算指令，密钥用于认证。第三方将处理上方内容，可能收费。不会附加身体档案、心情、活动能量或日记。")
                }
            }
            .navigationTitle("发送前确认").navigationBarTitleDisplayMode(.inline)
            .toolbar { SheetHeader(title: "取消") }
        }
    }

    private func prepare() {
        guard pending == nil else { return }
        typing = false
        errorText = nil
        guard description.count <= 2000 else { errorText = "请将描述缩短至 2000 字以内。"; return }
        if let library {
            accept(library, original: description)
        } else if cloud {
            do { review = try api.request(text: description, photo: photo) }
            catch { errorText = mealErrorMessage(error); settings = true }
        } else {
            run(nil)
        }
    }

    private func run(_ request: MealRequest?) {
        guard pending == nil else { return }
        let original = request?.text ?? description
        let image = request?.photo ?? photo
        startedAt = Date()
        pending = Task { @MainActor in
            defer {
                pending = nil
                startedAt = nil
            }
            do {
                try Task.checkCancellation()
                let result: MealEstimate
                if let request {
                    let key = try MealAPISettings.key(typed: "", endpoint: request.endpoint, saved: KeychainService.read)
                    result = try await MealAPI.estimate(request, key: key)
                } else {
                    result = try await AppleMealService.estimate(text: original, photo: image)
                }
                try Task.checkCancellation()
                feedbackSuccess += 1
                accept(result, original: original)
            } catch {
                if !Task.isCancelled {
                    feedbackError += 1
                    errorText = mealErrorMessage(error)
                }
            }
        }
    }

    private func accept(_ result: MealEstimate, original: String) {
        guard result.foods.count <= available else {
            errorText = "识别出 \(result.foods.count) 项，这餐还可以添加 \(available) 项。请减少食物后重试。"
            return
        }
        lastMethod = cloud ? "api" : "device"
        add(result, original.trimmed.isEmpty ? "照片估算（原图未保留）" : original)
        dismiss()
    }
}
