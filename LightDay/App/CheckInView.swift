import SwiftUI

private extension Mood {
    var face: String {
        switch self {
        case .veryLow: return "😞"
        case .low: return "🙁"
        case .calm: return "😌"
        case .happy: return "🙂"
        case .delighted: return "😄"
        }
    }
}

struct CheckInTiles: View {
    @EnvironmentObject private var model: LightDayModel
    @Environment(\.dynamicTypeSize) private var type
    let day: Day

    var body: some View {
        let mood = model.diary.mood(day)
        let body = model.diary.bodyCheck(day)
        let layout = type >= .xxLarge ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            Button { model.editor = .mood(day) } label: {
                VStack(alignment: .leading, spacing: 8) {
                    heading("心情", icon: "face.smiling", tint: .orange)
                    HStack(spacing: 5) {
                        if let mood { Text(mood.face).accessibilityHidden(true) }
                        Text(mood?.rawValue ?? "记下心情").font(.headline)
                    }
                    .frame(minHeight: 24)
                }
                .card(14)
            }
            .buttonStyle(PoisePressStyle()).accessibilityIdentifier("mood.open")
            .accessibilityLabel("\(day.label)心情")
            .accessibilityValue(mood?.rawValue ?? "未记录")

            Button { model.editor = .bodyCheck(day) } label: {
                VStack(alignment: .leading, spacing: 8) {
                    heading(body?.cardio == nil ? "身体评估" : "心肺体能参考", icon: "waveform.path.ecg", tint: Palette.mint)
                    Text(summary(body)).font(.subheadline.bold()).multilineTextAlignment(.leading)
                        .frame(minHeight: 24).minimumScaleFactor(0.85)
                }
                .card(14)
            }
            .buttonStyle(PoisePressStyle()).accessibilityIdentifier("body.open")
            .accessibilityLabel("\(day.label)身体评估")
            .accessibilityValue(body?.cardio.map { "心肺体能，" + $0.comparison.label } ?? summary(body))
        }
    }

    private func heading(_ title: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).foregroundStyle(tint)
            Text(title).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.caption2.bold()).foregroundStyle(.tertiary)
        }
    }

    private func summary(_ check: BodyCheck?) -> String {
        if let cardio = check?.cardio {
            switch cardio.comparison {
            case .closest(let group): return "接近 \(group.label)组"
            case .between: return "介于两组之间"
            case .unavailable: return "仅记录数值"
            case .above, .below: return cardio.comparison.label
            }
        }
        if let energy = check?.energy { return "精力" + energy.rawValue }
        if let recovery = check?.recovery { return recovery.rawValue }
        return "精力与体能年龄"
    }
}

struct MoodEditor: View {
    @EnvironmentObject private var model: LightDayModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    let day: Day
    @State private var removing = false
    @State private var problem: String?
    @State private var pickedCount = 0

    var body: some View {
        let current = model.diary.mood(day)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(day.fullLabel).font(.subheadline).foregroundStyle(.secondary)
                    Text(day == model.today ? "今天心情怎么样？" : "这天心情怎么样？").font(.title2.bold())
                    let layout = type >= .xxLarge ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 4))
                    layout {
                        ForEach(Mood.allCases, id: \.self) { mood in
                            Button { save(mood) } label: {
                                VStack(spacing: 7) {
                                    Text(mood.face).font(.system(size: 30)).accessibilityHidden(true)
                                    Text(mood.rawValue).font(.caption.bold())
                                }
                                .frame(maxWidth: .infinity, minHeight: 84)
                                .foregroundStyle(current == mood ? Palette.ink : .primary)
                                .background(
                                    current == mood
                                        ? AnyShapeStyle(LinearGradient(colors: [Color(red: 1, green: 0.87, blue: 0.28), Palette.sun],
                                                                       startPoint: .top, endPoint: .bottom))
                                        : AnyShapeStyle(Palette.input),
                                    in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                                )
                                .shadow(color: current == mood ? Palette.sun.opacity(0.28) : .clear, radius: 8, y: 4)
                            }
                            .buttonStyle(PoisePressStyle(scale: 0.94))
                            .accessibilityLabel(mood.rawValue)
                            .accessibilityAddTraits(current == mood ? .isSelected : [])
                            .accessibilityIdentifier("mood." + mood.rawValue)
                        }
                    }
                    Text("点选即保存，每天保留一个心情。只记在本机，不改变计划。")
                        .font(.footnote).foregroundStyle(.secondary)
                    if current != nil {
                        Button("删除这天的心情", role: .destructive) { removing = true }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .accessibilityIdentifier("mood.delete")
                    }
                }
                .padding()
            }
            .navigationTitle("记录心情").navigationBarTitleDisplayMode(.inline)
            .toolbar { SheetHeader() }
            .alert("删除\(day.label)的心情？", isPresented: $removing) {
                Button("删除", role: .destructive) { save(nil) }
                Button("取消", role: .cancel) {}
            }
            .savingError($problem)
            .sensoryFeedback(.impact(weight: .light), trigger: pickedCount)
        }
        .presentationDetents(type >= .xxLarge ? [.large] : [.medium, .large])
        .disabled(model.isSaving).interactiveDismissDisabled(model.isSaving)
    }

    private func save(_ mood: Mood?) {
        pickedCount += 1
        model.save(report: $problem, edit: { $0.setMood(mood, on: day) }) { dismiss() }
    }
}

struct BodyCheckEditor: View {
    @EnvironmentObject private var model: LightDayModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    let day: Day
    let saved: BodyCheck?
    @State private var energy: EnergyLevel?
    @State private var recovery: Recovery?
    @State private var reading: String
    @State private var group: CardioAgeGroup?
    @State private var sex: Sex?
    @State private var removing = false
    @State private var replacing = false
    @State private var problem: String?
    @FocusState private var typing: Bool

    init(day: Day, saved: BodyCheck?) {
        self.day = day
        self.saved = saved
        _energy = State(initialValue: saved?.energy)
        _recovery = State(initialValue: saved?.recovery)
        _reading = State(initialValue: saved?.cardio?.vo2Max.compact ?? "")
        _group = State(initialValue: saved?.cardio?.group)
        _sex = State(initialValue: saved?.cardio?.sex)
    }

    private var readingIssue: String? {
        if reading.trimmed.isEmpty { return nil }
        guard let value = reading.decimal, CardioReading.validValue(value) else {
            return "请核对单位，填写 1 至 100 的数值，最多两位小数。"
        }
        guard let group else { return "请选择测量时的年龄段。" }
        if group != .outside && sex == nil { return "请选择用于比较的性别组。" }
        return nil
    }

    private var draft: BodyCheck {
        var check = BodyCheck(day: day, energy: energy, recovery: recovery)
        if let value = reading.decimal, let group {
            check.cardio = CardioReading(vo2Max: value, group: group, sex: group == .outside ? nil : sex)
        }
        return check
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    choices("精力", values: EnergyLevel.allCases, selection: $energy)
                    choices("恢复感", values: Recovery.allCases, selection: $recovery)
                } header: { Text(day.fullLabel) }
                footer: {
                    Text("按这天的感受选择，点已选项可取消。可以只记一项，不需要设备或减重计划。")
                }
                cardioFields
                if let cardio = draft.cardio, readingIssue == nil {
                    CardioSummary(reading: cardio)
                }
                Section {
                    Button(saved == nil ? "保存评估" : "保存修改") {
                        if saved == nil { save() } else { replacing = true }
                    }
                    .buttonStyle(SunnyButton())
                    .disabled(readingIssue != nil || !draft.valid || saved == draft)
                    .accessibilityIdentifier("body.save")
                    if saved != nil {
                        Button("删除这天的身体评估", role: .destructive) { removing = true }
                            .accessibilityIdentifier("body.delete")
                    }
                } footer: {
                    Text("仅在本机保存，不改变热量目标。心情和身体评估分别记录。")
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("身体评估").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetHeader(title: "取消")
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") { typing = false }
                }
            }
            .alert("更新\(day.label)的身体评估？", isPresented: $replacing) {
                Button("确认更新") { save() }
                Button("取消", role: .cancel) {}
            } message: { Text("将替换这天的评估，已清空的项目也会移除。") }
            .alert("删除\(day.label)的身体评估？", isPresented: $removing) {
                Button("删除", role: .destructive) {
                    model.save(report: $problem, edit: { $0.removeBodyCheck(day) }) { dismiss() }
                }
                Button("取消", role: .cancel) {}
            } message: { Text("这天的心情和其他日记会保留。") }
            .savingError($problem)
            .sensoryFeedback(.selection, trigger: energy)
            .sensoryFeedback(.selection, trigger: recovery)
        }
        .disabled(model.isSaving).interactiveDismissDisabled(model.isSaving)
    }

    private func choices<T: RawRepresentable & Hashable>(_ title: String, values: [T], selection: Binding<T?>) -> some View where T.RawValue == String {
        let layout = type >= .xxLarge ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 6))
        return VStack(alignment: .leading, spacing: 9) {
            Text(title).font(.subheadline.bold())
            layout {
                ForEach(values, id: \.self) { item in
                    let selected = selection.wrappedValue == item
                    Button {
                        selection.wrappedValue = selected ? nil : item
                    } label: {
                        Text(item.rawValue).font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(selected ? Palette.ink : .primary)
                            .background(selected ? Palette.sun : Palette.input, in: Capsule())
                    }
                    .buttonStyle(PoisePressStyle(scale: 0.96))
                    .accessibilityLabel(title + "，" + item.rawValue)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("body." + item.rawValue)
                }
            }
        }
    }

    private var cardioFields: some View {
        Section {
            VStack(alignment: .leading, spacing: 7) {
                Text("最大摄氧量 VO₂max").font(.subheadline.bold())
                HStack {
                    TextField("留空可跳过", text: $reading)
                        .keyboardType(.decimalPad).focused($typing)
                        .accessibilityLabel("最大摄氧量，毫升每千克每分钟").accessibilityIdentifier("body.vo2")
                    Text("mL/kg/min").font(.footnote).foregroundStyle(.secondary)
                }
            }
            if !reading.trimmed.isEmpty {
                Picker("测量时年龄", selection: $group) {
                    Text("请选择").tag(CardioAgeGroup?.none)
                    ForEach(CardioAgeGroup.allCases, id: \.self) { item in
                        Text(item.label).tag(Optional(item))
                    }
                }
                .accessibilityIdentifier("body.age")
                if group != .outside {
                    Picker("参考性别组", selection: $sex) {
                        Text("请选择").tag(Sex?.none)
                        ForEach(Sex.allCases, id: \.self) { item in Text(item.rawValue).tag(Optional(item)) }
                    }
                    .accessibilityIdentifier("body.sex")
                }
                if let issue = readingIssue {
                    Label(issue, systemImage: "info.circle").font(.footnote).foregroundStyle(.secondary)
                }
            }
        } header: { Text("心肺体能年龄参考（可选）") }
        footer: {
            Text("手动填写已有的最大摄氧量，可在「健康 → 浏览 → 心脏 → 有氧适能」查看。手表提供估算值。没有数据可留空，Poise 不会读取此项。")
        }
    }

    private func save() {
        let value = draft
        guard value.valid, readingIssue == nil else { return }
        model.save(report: $problem, edit: { $0.setBodyCheck(value) }) { dismiss() }
    }
}

private struct CardioSummary: View {
    let reading: CardioReading

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text(reading.comparison.label).font(.headline).accessibilityIdentifier("body.result")
                if let sex = reading.sex, let mean = reading.group.mean(for: sex) {
                    Text("你所在的 \(reading.group.label)\(sex.rawValue)性组均值为 \(mean.oneDecimal) mL/kg/min。")
                        .font(.subheadline)
                    if reading.comparison == .above || reading.comparison == .below {
                        Text("数值超出四组均值的范围，无法据此推算更年轻或更年长的年龄。")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                } else {
                    Text("研究仅覆盖 20–59 岁。可保存数值，不作年龄段比较。").font(.subheadline)
                }
                Text("仅比较心肺体能，不能推算生物年龄或用于诊断。").font(.footnote).foregroundStyle(.secondary)
            }
            DisclosureGroup("对照依据") {
                if let sex = reading.sex {
                    ForEach(CardioAgeGroup.allCases, id: \.self) { group in
                        if let mean = group.mean(for: sex) {
                            LabeledContent(group.label, value: mean.oneDecimal + " mL/kg/min").font(.subheadline)
                        }
                    }
                }
                Text("按录入值与中国成人跑台研究中同性别各年龄组的峰值摄氧量均值比较，显示差值最小的组。超出均值范围时不外推。不同年龄段数值有重叠，手表估算与跑台实测方法不同。")
                    .font(.footnote).foregroundStyle(.secondary)
                if let source = URL(string: "https://pubmed.ncbi.nlm.nih.gov/38488145/") {
                    Link("查看研究 · Huang 等，2024", destination: source)
                }
            }
        } header: { Text("心肺体能对照") }
    }
}
