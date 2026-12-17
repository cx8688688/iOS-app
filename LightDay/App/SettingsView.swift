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
