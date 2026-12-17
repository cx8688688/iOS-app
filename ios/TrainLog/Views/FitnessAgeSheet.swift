import SwiftUI

struct FitnessAgeSheet: View {
    @EnvironmentObject private var store: WellbeingStore
    @EnvironmentObject private var health: HealthKitService
    @Environment(\.recordDay) private var recordDay
    @Binding var profile: BodyProfile
    @State private var draft = FitnessDraft(today: LocalDay(Date()))
    @State private var original = FitnessDraft(today: LocalDay(Date()))
    @State private var editing = false
    @State private var showProfile = false
    @State private var failed = false
    @State private var overwrite = false
    @State private var deletion: FitnessCheck?
    @FocusState private var focus: Field?

    private enum Field { case waist, pulse }
    private var today: LocalDay { LocalDay(recordDay) }
    private var records: [FitnessCheck] { store.journal.assessments }
    private var latest: FitnessCheck? { records.first }
    private var candidate: FitnessCheck? { draft.check(profile: profile, day: today) }
    private var dirty: Bool { draft != original }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if let latest, !editing {
                            result(latest)
                        } else {
                            intro
                            profileRow
                            if profile.hasProfile && FitnessCheck.ages.contains(profile.age) {
                                measurements
                                exercise
                                saveButton
                            }
                        }
                        method
                    }
                    .padding()
                    .disabled(store.busy)
                }
                .id(latest != nil && !editing)
                .scrollDismissesKeyboard(.immediately)
            }
            .navigationTitle("身体年龄")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(DraftDismissal(hasUnsavedInput: dirty, isSaving: store.busy))
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("收起键盘") { focus = nil }
                }
            }
            .sheet(isPresented: $showProfile) { BodyProfileSheet(profile: $profile) }
            .alert("更新今天的评估？", isPresented: $overwrite) {
                Button("取消", role: .cancel) {}
                Button("更新", role: .destructive) { save() }
            } message: { Text("每天保留一份，更新后会替换同一天的旧结果。") }
            .alert("删除这次评估？", isPresented: Binding(
                get: { deletion != nil }, set: { if !$0 { deletion = nil } }
            ), presenting: deletion) { entry in
                Button("取消", role: .cancel) {}
                Button("删除", role: .destructive) { remove(entry) }
            } message: { entry in Text("\(entry.day.label)的输入和结果将一起删除。") }
            .alert("未能更新评估", isPresented: $failed) {
                Button("好", role: .cancel) {}
            } message: { Text("原记录和输入已保留。请解锁设备并检查剩余空间后重试。") }
        }
        .tint(WellbeingStyle.teal)
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("估算体能年龄", systemImage: "figure.run").font(.headline)
            Text("结合年龄、性别、腰围、静息心率和运动习惯，看看你的心肺体能接近哪个年龄段。")
                .font(.subheadline)
            Text("仅作运动记录参考，无法测量生物年龄或判断健康风险。")
                .font(.footnote).foregroundStyle(WellbeingStyle.teal)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(WellbeingStyle.mint, in: RoundedRectangle(cornerRadius: 22))
    }

    private var profileRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                focus = nil
                showProfile = true
            } label: {
                HStack {
                    Label("身体档案", systemImage: "person.text.rectangle").font(.headline)
                    Spacer()
                    Text(profile.hasProfile ? "\(profile.sex.displayName) · \(profile.age) 岁" : "先确认档案")
                        .font(.subheadline)
                    Image(systemName: "chevron.right").font(.caption.bold())
                }
            }
            .accessibilityIdentifier("fitness.profile")
            if !profile.hasProfile {
                Text("请先核对年龄和性别，示例档案不参与计算。")
                    .font(.footnote).foregroundStyle(.secondary)
            } else if !FitnessCheck.ages.contains(profile.age) {
                Text("本版仅为 20 至 79 岁的成年人提供估算。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .glassCard()
    }

    private var measurements: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("身体指标").font(.headline)
            if let latest, latest.day != today {
                Text("已带入上次的腰围与运动习惯，请核对后重新填写静息心率。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            measurement("腰围", value: $draft.waist, unit: "cm", field: .waist, range: FitnessCheck.waistRange)
            Divider()
            measurement("静息心率", value: Binding(
                get: { draft.pulse }, set: { draft.pulse = $0; draft.pulseDays = 0 }
            ), unit: "次/分", field: .pulse, range: FitnessCheck.pulseRange)
            let average = health.snapshot.restingAverage
            if let bpm = average.value, FitnessCheck.pulseRange.contains(bpm) {
                Button {
                    focus = nil
                    draft.pulse = String(format: "%.1f", bpm)
                    draft.pulseDays = average.count
                } label: {
                    Label("使用近 7 日均值 \(String(format: "%.1f", bpm))（\(average.count) 天）", systemImage: "heart.fill")
                        .font(.subheadline.weight(.medium))
                }
                .accessibilityIdentifier("fitness.usePulse")
            }
            if draft.pulseDays > 0 {
                Text("已选苹果健康均值，保存时仅在本机保留数值和天数。").font(.caption).foregroundStyle(.secondary)
            } else if average.value == nil {
                Text("可手动填入静息心率，或在「今日状态」连接苹果健康后选用均值。")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func measurement(
        _ label: String, value: Binding<String>, unit: String, field: Field, range: ClosedRange<Double>
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label).font(.subheadline.weight(.medium))
                Spacer(minLength: 4)
                TextField("填写", text: value)
                    .keyboardType(.decimalPad).focused($focus, equals: field)
                    .multilineTextAlignment(.trailing).textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 108)
                    .accessibilityLabel("\(label)，\(unit)")
                    .accessibilityIdentifier(field == .waist ? "fitness.waist" : "fitness.pulse")
                Text(unit).font(.footnote).foregroundStyle(.secondary)
            }
            if !value.wrappedValue.isEmpty && FitnessDraft.number(value.wrappedValue).map(range.contains) != true {
                Text("请核对输入，支持 \(Int(range.lowerBound)) 至 \(Int(range.upperBound)) \(unit)。")
                    .font(.caption).foregroundStyle(AppTheme.failureRed)
            }
        }
    }

    private var exercise: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("平时怎样运动？").font(.headline)
            Text("按日常习惯选择，包含没有在 Vigor 记录的运动。").font(.footnote).foregroundStyle(.secondary)
            choices("每周频率", options: ExerciseFrequency.allCases, selection: $draft.frequency,
                    label: { $0.label })
            if let frequency = draft.frequency, frequency != .rarely {
                choices("每次时长", options: [false, true], selection: $draft.halfHour,
                        label: { $0 ? "至少 30 分钟" : "不足 30 分钟" })
                choices("通常强度", options: ExerciseEffort.allCases, selection: $draft.effort,
                        label: { $0.label })
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func choices<T: Hashable>(
        _ title: String, options: [T], selection: Binding<T?>, label: @escaping (T) -> String
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.medium))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 6),
                                     count: options.count == 3 ? 3 : 2), spacing: 6) {
                ForEach(options, id: \.self) { option in
                    let chosen = selection.wrappedValue == option
                    Button {
                        focus = nil
                        selection.wrappedValue = option
                    } label: {
                        Text(label(option)).font(.footnote.weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(chosen ? Color.white : AppTheme.textPrimary)
                            .background(chosen ? WellbeingStyle.teal : AppTheme.elevatedSurface,
                                        in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
            }
        }
    }

    private var saveButton: some View {
        VStack(spacing: 8) {
            if let entry = candidate, let value = entry.estimate {
                Text(entry == latest ? "今天已保存 · \(value.label)" : "预估\(value.label) · 尚未保存")
                    .font(.subheadline.bold())
                    .foregroundStyle(WellbeingStyle.teal)
                if let latest, entry != latest, let prior = latest.estimate {
                    Text("上次评估 \(latest.day.shortLabel) · \(prior.label)").font(.footnote).foregroundStyle(.secondary)
                }
            } else if draft.frequency != nil, FitnessDraft.number(draft.waist) != nil,
                      FitnessDraft.number(draft.pulse) != nil,
                      draft.frequency == .rarely || (draft.halfHour != nil && draft.effort != nil) {
                Text("这组数据超出可估算范围，请核对数值和单位。").font(.footnote)
            }
            Button {
                focus = nil
                if latest?.day == today { overwrite = true } else { save() }
            } label: {
                Text(store.busy ? "正在保存…" : "保存并查看评估")
                    .font(.headline).frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.borderedProminent)
            .disabled(candidate == nil || candidate == latest)
            .accessibilityIdentifier("fitness.save")
        }
    }

    private func result(_ entry: FitnessCheck) -> some View {
        VStack(spacing: 14) {
            FitnessResultCard(entry: entry, previous: records.dropFirst().first)
            Button {
                let start = FitnessDraft(previous: entry, today: today)
                draft = start
                original = start
                editing = true
            } label: {
                Text(entry.day == today ? "修改今天的评估" : "重新评估")
                    .font(.headline).frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("fitness.edit")
            VStack(alignment: .leading, spacing: 10) {
                Text("评估记录").font(.headline)
                ForEach(records) { record in
                    Divider()
                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("档案 \(record.sex.displayName) · \(record.age) 岁 · 腰围 \(String(format: "%.1f", record.waist)) cm")
                            Text("静息心率 \(String(format: "%.1f", record.pulse)) 次/分 · \(record.pulseDays == 0 ? "手填" : "苹果健康 \(record.pulseDays) 天均值")")
                            Text(record.activityLabel)
                            Button("删除这次评估", role: .destructive) { deletion = record }
                        }
                        .font(.footnote).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
                    } label: {
                        HStack {
                            Text(record.day.label)
                            Spacer()
                            Text(record.estimate?.label ?? "")
                        }
                        .font(.subheadline)
                    }
                }
            }
            .glassCard()
        }
    }

    private var method: some View {
        VStack(alignment: .leading, spacing: 10) {
            DisclosureGroup("如何计算与参考来源") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("采用挪威 HUNT 研究的分性别公式，用年龄、腰围、静息心率和运动指数估算峰值摄氧量。运动指数由频率、时长与强度相乘。每周不到一次或强度轻松时，此项按 0 计算。")
                    Text("Vigor 用 25、35、45、55、65、75 岁代表研究中从 20 多岁到 70 岁以上的六组人群，在相邻组的平均摄氧量之间做线性换算，取整显示。超过两端只标边界。")
                    Text("研究来自挪威健康成人。个体差异、测量方式和人群差异会影响估算。苹果健康近 7 个完整自然日的静息心率均值可作为近似输入。此年龄换算未经临床验证，不能用于诊断或决定运动强度。")
                    if let model = URL(string: "https://pubmed.ncbi.nlm.nih.gov/21502897/"),
                       let table = URL(string: "https://doi.org/10.1371/journal.pone.0064319"),
                       let survey = URL(string: "https://rosap.ntl.bts.gov/view/dot/42285/dot_42285_DS1.pdf#page=15") {
                        Link("HUNT 预测模型 · Nes 等", destination: model)
                        Link("运动指数编码 · 第 15 页", destination: survey)
                        Link("分年龄参考值 · Loe 等，表 2", destination: table)
                    }
                }
                .font(.footnote).padding(.top, 8)
            }
            Text("心理自评与睡眠不参与年龄换算。记录保存在本机，不发给 AI。已请求系统排除备份，换机或卸载后可能无法恢复。")
                .font(.caption).foregroundStyle(.secondary)
        }
        .glassCard()
    }

    private func save() {
        guard let entry = candidate else { return }
        Task {
            do {
                try await store.update { $0.put(entry) }
                reset()
            } catch { failed = true }
        }
    }

    private func remove(_ entry: FitnessCheck) {
        Task {
            do {
                try await store.update { $0.removeAssessment(on: entry.day) }
                reset()
            } catch { failed = true }
        }
    }

    private func reset() {
        original = FitnessDraft(today: today)
        draft = original
        editing = false
    }
}
