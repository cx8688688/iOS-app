import SwiftUI

enum SourceLinks {
    private static func link(_ title: String, _ raw: String) -> some View {
        Link(title, destination: URL(string: raw)!)
    }

    @ViewBuilder static var food: some View {
        link("广州市教育局 · 食物营养成分表（附录 1）",
             "https://jyj.gz.gov.cn/attachment/7/7151/7151444/8532594.pdf#page=103")
        link("米饭与馒头的热量参考", "https://www.bjcc.gov.cn/article/600329823.html")
    }

    @ViewBuilder static var energy: some View {
        link("Mifflin 等 · 静息能量预测方程", "https://pubmed.ncbi.nlm.nih.gov/2305711/")
        link("国家卫生健康委 · 体重管理指导原则（2024 年版）",
             "https://www.nhc.gov.cn/wjw/ylyjs/202412/b3d40e0141834897808ce6c9dce76a60/files/1736390749000_59785.pdf")
        link("NIDDK · 体重规划工具及适用范围", "https://www.niddk.nih.gov/bwp")
        link("CDC · 循序渐进地管理体重", "https://www.cdc.gov/healthy-weight-growth/losing-weight/index.html")
    }
}

struct SettingsView: View {
    @EnvironmentObject private var model: LightDayModel
    @EnvironmentObject private var health: ActiveEnergy
    @State private var showAI = false
    @State private var disconnect = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Image("Bowl").resizable().scaledToFit().frame(width: 56, height: 56).accessibilityHidden(true)
                        VStack(alignment: .leading) {
                            Text("Poise").font(.title2.bold())
                            if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
                               let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
                                Text("版本 \(version) · 构建 \(build)").font(.subheadline).foregroundStyle(.secondary)
                                    .accessibilityIdentifier("settings.version")
                            }
                        }
                    }
                    Text("计划、心情和身体评估随日记保存在这台 iPhone 上。Poise 不会把这些记录发送给饮食识别服务，也不访问 Vigor 的记录或密钥。卸载应用会移除本机日记。")
                        .font(.footnote)
                }
                Section {
                    Button { showAI = true } label: {
                        Label("饮食识别与 API 测试", systemImage: "sparkles")
                    }
                    .accessibilityIdentifier("settings.ai")
                } header: { Text("智能记餐") }
                footer: {
                    Text("本机可按克数换算食物，支持的设备还可使用 Apple 智能。也可以单独测试自己的文字和图片接口。每次使用第三方识别前都会让你核对发送内容，Poise 不保存照片。")
                }
                Section {
                    if let message = health.message { Text(message).font(.footnote) }
                    Button {
                        Task {
                            if health.enabled { await health.refresh(day: model.day) }
                            else { await health.connect(day: model.day) }
                        }
                    } label: {
                        if health.busy { ProgressView() }
                        else { Label(health.enabled ? "刷新活动能量" : "连接苹果健康", systemImage: "heart.fill") }
                    }
                    .disabled(health.busy)
                    if health.enabled {
                        Button("停止读取", role: .destructive) { disconnect = true }
                            .disabled(health.busy)
                    }
                } header: { Text("苹果健康 · 可选") }
                footer: {
                    Text("仅读取所选日期的活动能量以调整参考热量。没有可读数据时沿用计划值。不会写入健康，也不会把活动能量发送给识别服务。")
                }
                Section("计算与食物参考") {
                    NavigationLink("参考热量怎么算") { CalculationGuide() }
                    SourceLinks.food
                }
                Section {
                    NavigationLink {
                        PrivacyPolicyView()
                    } label: {
                        Label("隐私政策", systemImage: "hand.raised")
                    }
                    .accessibilityIdentifier("settings.privacy")
                    NavigationLink {
                        SupportView()
                    } label: {
                        Label("联系支持", systemImage: "questionmark.circle")
                    }
                    .accessibilityIdentifier("settings.support")
                } header: { Text("隐私与支持") }
                footer: {
                    Text("Poise 无账号、无广告、无第三方统计。日记只保存在这台 iPhone 上。")
                }
            }
            .navigationTitle("设置").navigationBarTitleDisplayMode(.inline)
            .toolbar { SheetHeader() }
            .sheet(isPresented: $showAI) { AISettingsView() }
            .alert("停止读取活动能量？", isPresented: $disconnect) {
                Button("停止读取", role: .destructive) { health.disconnect() }
                Button("取消", role: .cancel) {}
            } message: {
                Text("将清除内存中的活动能量。系统授权请在健康 App 中管理。")
            }
        }
    }
}

struct EnergyDetails: View {
    @EnvironmentObject private var model: LightDayModel
    @EnvironmentObject private var health: ActiveEnergy
    var body: some View {
        let day = model.day
        let intake = Nutrients(model.diary.entries(day))
        NavigationStack {
            Form {
                Section(day.fullLabel) {
                    LabeledContent("记录摄入", value: "\(intake.kcal) 千卡")
                    if intake.partial { Text("营养素仅合计已填写的项目。").font(.caption) }
                }
                if let ref = model.diary.reference(day, activeKcal: health.value(on: day)) {
                    Section("参考值明细 · 千卡") {
                        LabeledContent("估计静息消耗", value: String(ref.resting))
                        LabeledContent("日常消耗（含静息）", value: String(ref.baseline))
                        LabeledContent("已包含的活动", value: String(ref.baseline - ref.resting))
                        LabeledContent("苹果健康活动能量", value: ref.active.map { String($0) } ?? "未读取")
                        LabeledContent("额外活动", value: "+\(ref.extra)")
                        LabeledContent("计划调整", value: "−\(ref.adjustment)")
                        LabeledContent("当日参考", value: String(ref.total)).font(.headline)
                        if ref.limited { Text("计划调整量已收窄，实际节奏可能较慢。").font(.footnote) }
                    }
                    if intake.kcal > ref.total {
                        Text("一天超出参考值不用靠跳餐或加练补偿。下一餐继续按平常节奏记录。")
                    }
                } else {
                    Text("这一天没有启用热量缺口。摄入数字只统计你记录的食物。")
                }
                NavigationLink("了解计算方法与适用范围") { CalculationGuide() }
            }
            .navigationTitle("热量详情").navigationBarTitleDisplayMode(.inline)
            .toolbar { SheetHeader() }
        }
    }
}

struct CalculationGuide: View {
    var body: some View {
        List {
            Section("适用范围") {
                Text("自动计划供 18 至 79 岁成人参考。孕期、哺乳期、有进食障碍史或需遵循专业饮食方案时，请使用单纯记录模式并咨询专业人员。")
                Text("BMI 仅作筛查。目标 BMI 低于 18.5 或每周目标超过 0.9 公斤时，Poise 不会生成热量缺口。")
            }
            Section("计划如何计算") {
                Text("按 Mifflin–St Jeor 方程，用起始体重、身高、年龄和公式性别估算静息消耗。日常消耗约为静息消耗乘以活动系数。")
                ForEach(Activity.allCases, id: \.self) { level in
                    LabeledContent(level.rawValue, value: "× \(String(level.multiplier))")
                }
                Text("将目标差值按每公斤 7700 千卡粗略换算，再按计划天数分摊。每日调整不超过 500 千卡、日常消耗的 15%，也不把参考值压到 1500 千卡或估计静息消耗以下。无法给出正缺口时只记录。")
                Text("活动系数、调整上限和暂停条件是产品设定。体重变化并非线性，复盘日不代表承诺达标日期。需要个体化建议时请咨询专业人员。")
            }
            Section("苹果健康") {
                Text("当日参考 = 日常消耗 − 计划调整 + 额外活动。只补入苹果健康活动能量超出日常活动估值的部分。回看时按当前可读记录重新计算。")
            }
            Section("延伸阅读") { SourceLinks.energy }
        }
        .navigationTitle("计算方法").navigationBarTitleDisplayMode(.inline)
    }
}

struct PrivacyPolicyView: View {
    var body: some View {
        List {
            Section("本机优先") {
                Text("Poise 没有账号系统，开发者不运营接收日记数据的服务器。减重计划、身体档案、饮食、饮水、心情、身体状态、每周餐单和趋势只保存在这台 iPhone 上，开发者无法访问。")
                Text("Poise 不包含广告，不包含第三方统计或行为分析 SDK，不会把你的数据用于广告、营销或数据挖掘，也不会出售你的数据。")
            }
            Section("苹果健康 · 可选") {
                Text("只有在你主动连接并授权后，Poise 才会读取所选日期的活动能量，用于在本机核对每日参考热量。Poise 不会向“健康”写入数据，不会上传活动能量，也不会把它发送给饮食识别服务。你可以随时在“健康”App 中撤销授权，或在 Poise 设置中停止读取。")
            }
            Section("智能记餐与第三方 API · 可选") {
                Text("食物表克数换算和 Apple 智能本机估算完全在本机完成，不发送数据。")
                Text("你也可以填写自己在第三方服务商处开通的 API。开发者不提供、不转售 AI 服务，费用由你与服务商直接结算。每次发送前，Poise 都会展示将要发送的文字或照片、目标地址和模型，只有你确认后才会发送。发送内容仅限本次记餐的文字或照片和估算指令，不附带身体档案、心情、活动能量或历史日记。")
                Text("照片会先在本机缩小并重新编码，去除拍摄时间、地点等元数据；Poise 不在记录中保存原图。API 密钥按服务地址分别保存在 iPhone 钥匙串中。第三方服务商如何处理你发送的内容，由其自身隐私政策决定，使用前请自行查阅。")
            }
            Section("相机与照片") {
                Text("只有在你选择拍照记餐时，Poise 才会使用相机，或读取你从相册中选定的照片。照片仅用于当次估算，Poise 不会扫描你的相册。")
            }
            Section("保存与删除") {
                Text("本机日记随 App 保存在这台 iPhone 上；卸载 Poise 会删除本机日记且不可恢复，请提前自行留存需要的数据。你可以在 App 内删除单条记录，在“饮食识别与 API 测试”中删除已保存的 API 密钥。开发者不持有你的日记，服务器上没有副本可供导出或恢复。")
            }
            Section("适用范围与健康声明") {
                Text("自动减重计划面向 18 岁及以上成人，未满 18 岁者不应使用减重计划功能。")
                Text("参考热量、计划和食物估算均为基于公开公式与食物成分表的估算值，可能存在误差，不构成医疗诊断、治疗或营养处方建议。孕期、哺乳期、有进食障碍史或需遵循专业饮食方案时，请使用单纯记录模式并咨询专业人员。")
            }
            Section("政策变更") {
                Text("如果 Poise 的数据处理方式发生变化，例如未来增加官方云端服务或账号同步，我们会先更新隐私政策并在更新说明中提示，新的数据流只会在你知情并同意后启用。")
            }
        }
        .navigationTitle("隐私政策").navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("privacy.page")
    }
}

struct SupportView: View {
    var body: some View {
        List {
            Section("智能记餐怎么用") {
                Text("输入克数，例如“熟米饭 150 克，鸡蛋 50 克”，Poise 用内置食物表在本机换算，无需网络和配置。")
                Text("支持的设备上可用 Apple 智能以文字或照片在本机估算，可用性取决于 iPhone 型号、系统版本和 Apple 智能设置，可在“饮食识别与 API 测试”中查看。")
                Text("所有估算先生成草稿，你核对修改后再保存。估算值可能有误差，请以实际份量和食品标签为准。")
            }
            Section("配置自己的 API") {
                Text("1. 在服务商处开通 API 并创建密钥；Poise 预置通义千问和 DeepSeek 示例，也可填写其他兼容 Chat Completions 的 HTTPS 地址。")
                Text("2. 在“设置 → 饮食识别与 API 测试”点选服务示例，粘贴密钥，先用快速测试确认文字和图片接口可用，再点“保存”。")
                Text("API 费用由你与服务商直接结算。密钥保存在 iPhone 钥匙串中，请不要把密钥发给任何人。")
            }
            Section("测试报错怎么办") {
                Text("密钥无效：确认密钥属于该地址对应的账号且已开通相应模型。余额不足：到服务商控制台确认余额和用量限制。模型不存在：核对模型 ID，照片估算需要视觉模型。网络超时：检查网络后重试，或改用食物表和手动记录，输入不会丢失。")
            }
            Section("数据与换机") {
                Text("日记只保存在这台 iPhone 上，没有服务器副本，卸载会删除且无法恢复。目前 Poise 没有云同步，换手机前请自行留存重要数据。")
                Text("单条记录可在 App 内删除；API 密钥可在“饮食识别与 API 测试”中按地址删除；苹果健康授权可在“健康”App 中撤销。")
            }
            Section("参考热量") {
                Text("Poise 按 Mifflin–St Jeor 方程估算静息消耗，结合活动系数和目标计算每日参考热量并设有安全下限。自动计划供 18 至 79 岁成人参考，完整说明见“参考热量怎么算”。")
            }
            Section("联系我们") {
                Link(destination: URL(string: "mailto:2621904920@qq.com")!) {
                    Label("2621904920@qq.com", systemImage: "envelope")
                }
                .accessibilityIdentifier("support.email")
                Text("请附上 iPhone 型号、iOS 版本、Poise 版本和问题截图。不要发送 API 密钥。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("联系支持").navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("support.page")
    }
}
