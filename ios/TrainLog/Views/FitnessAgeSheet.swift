import SwiftData
import SwiftUI

struct FitnessAgeSheet: View {
    @EnvironmentObject private var store: WellbeingStore
    @EnvironmentObject private var health: HealthKitService
    @Environment(\.recordDay) private var recordDay
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(filter: #Predicate<WorkoutSession> { $0.statusRaw == "completed" })
    private var sessions: [WorkoutSession]
    @Binding var profile: BodyProfile
    @State private var draft = FitnessDraft(today: LocalDay(Date()))
    @State private var original = FitnessDraft(today: LocalDay(Date()))
    @State private var editing = false
    @State private var prepared = false
    @State private var showProfile = false
    @State private var failed = false
    @State private var overwrite = false
    @State private var deletion: Removal?
    @State private var refresh = UUID()
    @State private var authorize = false
    @State private var filling = false
    @State private var notice: String?
    @FocusState private var focus: LifestyleMetric?

    private static let inputOrder: [LifestyleMetric] = [
        .waist, .pulse, .sleep, .regularity, .steps, .lowZone, .highZone, .strength, .oxygen, .fat
    ]

    private struct Removal {
        let day: LocalDay
        let legacy: Bool
    }

    private struct ReadKey: Equatable {
        let day: LocalDay
        let age: Int?
        let refresh: UUID
    }

    private var today: LocalDay { LocalDay(recordDay) }
    private var records: [LifestyleCheck] { store.journal.lifestyleChecks }
    private var legacy: [FitnessCheck] { store.journal.assessments }
    private var latest: LifestyleCheck? { records.first(where: { $0.day <= today }) }
    private var showEditor: Bool { editing || latest == nil }
    private var eligible: Bool { profile.hasProfile && FitnessCheck.ages.contains(profile.age) }
    private var candidate: LifestyleCheck? { draft.snapshot(profile: profile, day: today) }
    private var dirty: Bool { showEditor && draft != original }
    private var readKey: ReadKey {
        ReadKey(day: today, age: showEditor && eligible ? profile.age : nil, refresh: refresh)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                WellbeingStyle.pageGradient.ignoresSafeArea()
                ScrollViewReader { scroll in
                    VStack(spacing: 0) {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 16) {
                                if let latest, !showEditor {
                                    result(latest, scroll: scroll)
                                } else {
                                    intro
                                    profileRow
                                    if eligible {
                                        automaticFill
                                        fields("基础指标", [.waist, .pulse])
                                        exercise.id(LifestyleMetric.habit)
                                        fields("睡眠与日常活动", [.sleep, .regularity, .steps])
                                        fields("每周训练", [.lowZone, .highZone, .strength])
                                        fields("心肺与身体成分", [.oxygen, .fat])
                                    }
                                }
                                if !legacy.isEmpty && (!showEditor || latest == nil) { legacyRecords }
                                method
                            }
                            .padding()
                            .disabled(store.busy)
                        }
                        .id(showEditor)
                        .scrollDismissesKeyboard(.immediately)
                        if showEditor && eligible {
                            if let metric = focus {
                                InputNavigationBar(fields: Self.inputOrder, selected: metric, title: metric.title) {
                                    focus = $0
                                }
                            } else {
                                saveButton(scroll)
                            }
                        }
                    }
                }
            }
            .navigationTitle("身体年龄")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(DraftDismissal(hasUnsavedInput: dirty, isSaving: store.busy))
            .task(id: readKey) { await prefill() }
            .sheet(isPresented: $showProfile) { BodyProfileSheet(profile: $profile) }
            .alert("更新今天的评估？", isPresented: $overwrite) {
                Button("取消", role: .cancel) {}
                Button("更新", role: .destructive) { save() }
            } message: { Text("每天保留一份生活方式评估，更新会替换今天的旧结果。旧版心肺记录单独保留。") }
            .alert("删除这次评估？", isPresented: Binding(
                get: { deletion != nil }, set: { if !$0 { deletion = nil } }
            ), presenting: deletion) { item in
                Button("取消", role: .cancel) {}
                Button("删除", role: .destructive) { remove(item) }
            } message: { item in
                Text("\(item.day.label)的\(item.legacy ? "旧版心肺" : "生活方式")评估将从本机删除。苹果健康记录不受影响。")
            }
            .alert("未能更新评估", isPresented: $failed) {
                Button("好", role: .cancel) {}
            } message: { Text("原记录和输入已保留。请解锁设备并检查剩余空间后重试。") }
        }
        .tint(WellbeingStyle.teal)
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("生活方式参考年龄", systemImage: "leaf.fill").font(.headline)
            Text("用睡眠、活动、心肺和身体数据做对照。至少填 2 类、3 项，缺项可留空。")
                .font(.subheadline)
            if prepared, eligible, let previous = latest?.day ?? legacy.first(where: { $0.day <= today })?.day {
                Text("已带入 \(previous.shortLabel) 的记录。请核对沿用值，不适用时可直接清空。")
                    .font(.footnote)
            }
            Text("仅作习惯记录，不能测量生物年龄或衰老速度。")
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
                    Text(profile.hasProfile ? "\(profile.sex.displayName) · \(profile.age) 岁 · \(Int(profile.heightCm)) cm" : "先确认档案")
                        .font(.subheadline)
                    Image(systemName: "chevron.right").font(.caption.bold())
                }
            }
            .accessibilityIdentifier("fitness.profile")
            if !profile.hasProfile {
                Text("请先核对年龄、性别和身高，示例档案不参与计算。")
                    .font(.footnote).foregroundStyle(.secondary)
            } else if !eligible {
                Text("本版仅为 20 至 79 岁的成年人提供估算。").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .glassCard()
    }

    private var automaticFill: some View {
        VStack(alignment: .leading, spacing: 8) {
            if health.isAvailable {
                Button {
                    focus = nil
                    authorize = !health.hasRequestedLifestyle
                    refresh = UUID()
                } label: {
                    HStack {
                        Label(health.hasRequestedLifestyle ? "刷新苹果健康数据" : "从苹果健康自动填入", systemImage: "heart.text.square.fill")
                            .font(.headline)
                        Spacer()
                        if filling { ProgressView() }
                    }
                    .frame(minHeight: 30)
                }
                .disabled(filling)
                .accessibilityIdentifier("fitness.read")
                Text("可选读睡眠、静息心率、步数、腰围、体脂、最大摄氧量、训练与训练心率。仅在本机填表，不写回健康，不发给 AI。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if let notice {
                Text(notice).font(.footnote).foregroundStyle(WellbeingStyle.teal)
            }
        }
        .glassCard()
    }

    private func fields(_ title: String, _ metrics: [LifestyleMetric]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            ForEach(metrics) { metric in
                if metric != metrics.first { Divider() }
                field(metric)
            }
            if metrics.contains(.regularity) {
                Text("入睡波动是近 7 晚入睡时刻的标准差，单位为分钟。没有记录可留空。")
                    .font(.caption).foregroundStyle(.secondary)
            } else if metrics.contains(.lowZone) {
                Text("统计此前 7 个完整自然日。优先使用苹果健康的五区记录，缺少时按训练心率估算。填写时请排除力量训练时长。")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func field(_ metric: LifestyleMetric) -> some View {
        let layout = typeSize >= .xxLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 8))
        return VStack(alignment: .leading, spacing: 4) {
            layout {
                HStack(spacing: 6) {
                    Image(systemName: metric.icon).foregroundStyle(metric.group.ink).frame(width: 22)
                    Text(metric.title).font(.subheadline.weight(.medium))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 6) {
                    TextField("选填", text: Binding(get: { draft[metric] }, set: { draft[metric] = $0 }))
                        .keyboardType(metric == .steps ? .numberPad : .decimalPad)
                        .focused($focus, equals: metric)
                        .multilineTextAlignment(.trailing).textFieldStyle(.roundedBorder)
                        .frame(width: 84)
                        .accessibilityLabel("\(metric.title)，\(metric.unit)")
                        .accessibilityIdentifier("fitness.\(metric.rawValue)")
                    Text(metric.unit).font(.footnote).foregroundStyle(.secondary)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            if draft.invalid(metric) {
                Text("请填 \(metric.range.lowerBound.formatted()) 至 \(metric.range.upperBound.formatted()) \(metric.unit)\(metric == .steps ? "，步数用整数" : "")。")
                    .font(.caption).foregroundStyle(AppTheme.failureRed)
            } else if let source = draft.sources[metric] {
                Text((source.date == today ? "" : "沿用 · ") + source.origin(on: today))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var exercise: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("平时怎样运动？").font(.headline)
                Spacer()
                if draft.frequency != nil {
                    Button("清空") {
                        draft.frequency = nil
                        draft.halfHour = nil
                        draft.effort = nil
                    }
                    .font(.subheadline)
                }
            }
            Text("选填。与腰围、静息心率一起用于心肺对照。已有每周训练时长时，问卷不会重复加减岁数。")
                .font(.footnote).foregroundStyle(.secondary)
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
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
            }
        }
    }

    private func saveButton(_ scroll: ScrollViewProxy) -> some View {
        let preview = candidate
        return VStack(spacing: 6) {
            Group {
                if let entry = preview, entry.valid {
                    Text(entry == latest ? "今天已保存 · \(entry.label)" : "预估 \(entry.label) · 已计入 \(entry.metrics.count) 项")
                        .foregroundStyle(WellbeingStyle.teal)
                } else if draft.inputs.keys.contains(where: draft.invalid) {
                    Text("请先更正标红的数值和单位。").foregroundStyle(AppTheme.failureRed)
                } else if draft.frequency != nil && draft.habit == nil {
                    let missing = [draft.halfHour == nil ? "每次时长" : nil, draft.effort == nil ? "通常强度" : nil]
                        .compactMap { $0 }.joined(separator: "和")
                    Button {
                        withAnimation { scroll.scrollTo(LifestyleMetric.habit, anchor: .center) }
                    } label: {
                        Label("补填\(missing)，或清空问卷", systemImage: "arrow.up.circle.fill")
                            .frame(minHeight: 36)
                    }
                    .accessibilityIdentifier("fitness.completeExercise")
                } else if let preview, preview.hasCoverage {
                    Text("请检查身体档案和每周训练总时长。")
                } else {
                    Text("已计入 \(preview?.metrics.count ?? 0) 项，至少需要 2 类、3 项。")
                }
            }
            .font(.footnote.weight(.medium))
            .multilineTextAlignment(.center)
            Button {
                focus = nil
                if latest?.day == today { overwrite = true } else { save() }
            } label: {
                Text(store.busy ? "正在保存…" : "保存并查看评估")
                    .font(.headline).frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.borderedProminent)
            .disabled(store.busy || filling || preview?.valid != true || preview == latest)
            .accessibilityIdentifier("fitness.save")
        }
        .padding(.horizontal).padding(.vertical, 9)
        .background(.regularMaterial)
    }

    private func result(_ entry: LifestyleCheck, scroll: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            LifestyleResultCard(
                entry: entry,
                previous: records.first { $0.day < entry.day },
                onEdit: {
                    focus = nil
                    beginDraft()
                    editing = true
                },
                onAskAI: {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                        scroll.scrollTo("fitness.aiCard", anchor: .center)
                    }
                }
            )
            let links = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 12))
            links { resultLinks(scroll) }
            LifestyleFactors(entry: entry)
                .id("fitness.factors")
            LifestyleTrend(records: records, end: recordDay)
                .id("fitness.trend")
            cardio(entry)
            AIQuestionCard(placeholder: "例如，睡眠规律和时长有什么区别？")
                .id("fitness.aiCard")
            VStack(alignment: .leading, spacing: 10) {
                Text("评估记录").font(.headline)
                ForEach(records) { record in
                    Divider()
                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("档案 \(record.sex.displayName) · \(record.age) 岁 · \(Int(record.heightCm)) cm")
                            ForEach(record.effects) { item in
                                HStack {
                                    Text(item.metric.title)
                                    Spacer()
                                    if let value = record.readings[item.metric]?.value {
                                        Text("\(item.metric.format(value)) \(item.metric.unit)")
                                    }
                                    Text(item.label).bold()
                                }
                            }
                            if let habit = record.habit { Text(habit.label) }
                            Button("删除这次评估", role: .destructive) {
                                deletion = Removal(day: record.day, legacy: false)
                            }
                        }
                        .font(.footnote).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
                    } label: {
                        HStack {
                            Text(record.day.label)
                            Spacer()
                            Text(record.label).bold()
                        }
                        .font(.subheadline)
                    }
                }
            }
            .glassCard()
        }
    }

    @ViewBuilder
    private func resultLinks(_ scroll: ScrollViewProxy) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                scroll.scrollTo("fitness.factors", anchor: .top)
            }
        } label: {
            Label("查看影响因素", systemImage: "list.bullet")
                .frame(minHeight: 44)
        }
        .accessibilityIdentifier("fitness.jump.factors")

        Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                scroll.scrollTo("fitness.trend", anchor: .top)
            }
        } label: {
            Label("查看周趋势", systemImage: "chart.line.uptrend.xyaxis")
                .frame(minHeight: 44)
        }
        .accessibilityIdentifier("fitness.jump.trend")
    }

    private func cardio(_ entry: LifestyleCheck) -> some View {
        let estimated = entry.heartCheck?.estimate
        let oxygen = entry.readings[.oxygen]
        return VStack(alignment: .leading, spacing: 10) {
            Label("心肺体能对照", systemImage: "lungs.fill").font(.headline)
            if let value = oxygen?.value ?? estimated?.peak {
                let mean = entry.referenceOxygen
                let title = oxygen == nil ? "问卷估算峰值摄氧量" : "最大摄氧量"
                Text("\(title) · \(String(format: "%.1f", value)) mL/kg/min")
                    .font(.subheadline.bold())
                Text("档案年龄组均值 \(String(format: "%.1f", mean))，差值 \(String(format: "%+.1f", value - mean)) mL/kg/min。")
                    .font(.subheadline)
                if let estimate = estimated {
                    let source = oxygen == nil ? "心肺体能年龄" : "另按问卷估算 \(String(format: "%.1f", estimate.peak)) mL/kg/min"
                    Text("\(source) · \(estimate.label)").font(.subheadline).foregroundStyle(WellbeingStyle.teal)
                    if estimate.boundary != nil {
                        Text("问卷结果超出年龄参考表，只显示边界，不限制上方生活方式参考年龄。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Text("心肺对照独立显示。问卷估算的摄氧量不会再换算成加减岁数。")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("填入最大摄氧量可与年龄组对照，补全腰围、静息心率和运动问卷可查看体能估算。")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var legacyRecords: some View {
        DisclosureGroup("旧版心肺评估 · \(legacy.count) 次") {
            VStack(spacing: 12) {
                Text("保留当时的输入和算法，不计入生活方式周趋势。")
                    .font(.footnote).foregroundStyle(.secondary)
                ForEach(legacy) { entry in
                    DisclosureGroup("\(entry.day.label) · \(entry.estimate?.label ?? "")") {
                        FitnessResultCard(entry: entry, previous: legacy.first { $0.day < entry.day })
                        Button("删除此旧版记录", role: .destructive) {
                            deletion = Removal(day: entry.day, legacy: true)
                        }
                    }
                }
            }
            .padding(.top, 8)
        }
        .glassCard()
    }

    private var method: some View {
        VStack(alignment: .leading, spacing: 10) {
            DisclosureGroup("关于身体年龄") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("生活方式参考年龄 v1")
                        .font(.subheadline.bold())
                    Text("按档案年龄加上各项调整。先把每项四舍五入到 0.1 岁，再相加。小数便于核对变化，不代表测量精度。每项系数和上限由 Vigor 自定，未经过临床验证。展开影响因素可看具体规则。")
                    Text("睡眠统计近 7 晚 18 时到次日中午的已睡时段，重叠只算一次。按入睡时刻计算波动时只用睡眠达到 2 小时的夜晚。步数、静息心率和训练使用昨天结束的 7 个完整自然日，均值只计有记录的日期。腰围、体脂、最大摄氧量优先取近 90 天内的最新记录。")
                    Text("非力量训练优先采用苹果健康的五区时长，前三个区合为 Z1–Z3，后两个区合为 Z4–Z5。跨统计周期、重叠或缺少完整分区记录时，以估计最大心率（208 − 0.7 × 档案年龄）的 80% 分开，可能与手表个人分区不同。")
                    Text("估算按心率序列记录的时段统计，单点间隔不超过 30 秒才连接。跳过暂停和与力量训练重合的时段，两组累计不足 1 分钟不填。Vigor 计时完练与苹果健康力量训练按时间去重。")
                    Text("运动问卷指数 = 频率（0、1、2、3）× 时长（1、1.5）× 强度（0、5、10）。腰围、静息心率和指数用于 HUNT 心肺估算。按挪威研究分组，在 25 至 75 岁的代表点间换算。个人差异可能很大。")
                    Text("睡眠、运动和心肺资料仅供选择参考点。各项加减岁数是应用规则，请勿据此诊断或调整用药、训练强度。")
                    ForEach(Self.references, id: \.url) { item in
                        if let url = URL(string: item.url) { Link(item.label, destination: url) }
                    }
                }
                .font(.footnote).padding(.top, 8)
            }
            Text("记录仅保存在本机，不发给 AI。已请求系统排除备份，换机或卸载后可能无法恢复。")
                .font(.caption).foregroundStyle(.secondary)
        }
        .glassCard()
    }

    private static let references: [(label: String, url: String)] = [
        ("睡眠时长与规律 · 美国心脏协会", "https://www.heart.org/en/healthy-living/healthy-lifestyle/sleep/what-is-good-sleep-and-how-much-do-i-need"),
        ("入睡时间波动 · MESA 研究", "https://pubmed.ncbi.nlm.nih.gov/32138974/"),
        ("身体活动 · 世界卫生组织", "https://www.who.int/europe/news-room/fact-sheets/item/physical-activity"),
        ("日均步数 · 系统综述", "https://pubmed.ncbi.nlm.nih.gov/40713949/"),
        ("最大心率估计 · Tanaka 等", "https://pubmed.ncbi.nlm.nih.gov/11153730/"),
        ("HUNT 预测模型 · Nes 等", "https://pubmed.ncbi.nlm.nih.gov/21502897/"),
        ("运动指数编码 · 第 15 页", "https://rosap.ntl.bts.gov/view/dot/42285/dot_42285_DS1.pdf#page=15"),
        ("分年龄参考值 · Loe 等，表 2", "https://doi.org/10.1371/journal.pone.0064319"),
        ("体脂分组 · Gallagher 等", "https://pubmed.ncbi.nlm.nih.gov/10966886/"),
        ("腰高比 · NICE", "https://www.nice.org.uk/guidance/ng246/chapter/Identifying-and-assessing-overweight-obesity-and-central-adiposity")
    ]

    private func beginDraft() {
        let seed = FitnessDraft(previous: legacy.first { $0.day <= today }, today: today, last: latest)
        draft = seed
        original = seed
        notice = nil
        prepared = true
    }

    @MainActor
    private func prefill() async {
        guard showEditor else { return }
        if !prepared { beginDraft() }
        let token = readKey
        guard let age = token.age else { filling = false; return }
        filling = true
        defer { if !Task.isCancelled { filling = false } }
        if authorize {
            authorize = false
            do { try await health.requestLifestyleRead() }
            catch {
                if !Task.isCancelled { notice = "未完成健康授权。保留现有输入，可重试或手动填写。" }
                return
            }
        }
        let now = Date()
        guard let week = LifestyleSummary.week(before: now), LocalDay(now) == token.day else { return }
        let local = sessions.compactMap { session -> DateInterval? in
            guard let end = session.endedAt, end > session.startedAt, end > week.start, session.startedAt < week.end,
                  session.exercises.contains(where: { $0.sets.contains(where: \.isCompleted) }) else { return nil }
            return DateInterval(start: session.startedAt, end: end)
        }
        let readings = await health.lifestyleReadings(asOf: now, age: age, localStrength: local)
        guard !Task.isCancelled, readKey == token, showEditor else { return }
        draft.apply(readings, on: token.day)
        original.apply(readings, on: token.day)
        if !readings.isEmpty {
            notice = "读取到 \(readings.count) 项。手动修改优先，请核对来源和日期。"
        } else if health.hasRequestedLifestyle {
            notice = "没有读到可用记录。可在健康 App 检查记录与读取权限，或手动填写。"
        }
    }

    private func save() {
        guard let entry = candidate, entry.valid, !filling, !store.busy, entry.day == LocalDay(Date()) else { return }
        Task {
            do {
                try await store.update { $0.put(entry) }
                reset()
            } catch { failed = true }
        }
    }

    private func remove(_ item: Removal) {
        let removesPrefill = item.legacy && latest == nil && legacy.first(where: { $0.day <= today })?.day == item.day
        Task {
            do {
                try await store.update { journal in
                    if item.legacy { journal.removeAssessment(on: item.day) }
                    else { journal.removeLifestyle(on: item.day) }
                }
                if removesPrefill {
                    let previousDraft = draft
                    let previousOriginal = original
                    beginDraft()
                    draft.retainEdits(from: previousDraft, original: previousOriginal)
                    refresh = UUID()
                } else if !item.legacy || !showEditor {
                    reset()
                }
            } catch { failed = true }
        }
    }

    private func reset() {
        original = FitnessDraft(today: today)
        draft = original
        prepared = false
        editing = false
        notice = nil
    }
}
