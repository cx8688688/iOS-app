import SwiftUI

struct WeightEditor: View {
    @EnvironmentObject private var model: LightDayModel
    @Environment(\.dismiss) private var dismiss
    @State private var day: Day
    @State private var kilograms: String
    @State private var problem: String?
    @State private var confirmDelete = false
    @State private var confirmReplace = false
    @State private var finished = false
    @FocusState private var editing: Bool

    init(day: Day, value: Double?) {
        _day = State(initialValue: day)
        _kilograms = State(initialValue: value?.oneDecimal ?? "")
    }

    private var parsed: Double? {
        guard let value = kilograms.decimal, (15...500).contains(value) else { return nil }
        return (value * 10).rounded() / 10
    }

    private var previous: Double? { model.diary.weight(day) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    DatePicker("称重日期", selection: Binding(
                        get: { day.date },
                        set: { date in
                            day = min(model.today, Day(date))
                            kilograms = model.diary.weight(day)?.oneDecimal ?? ""
                        }
                    ), in: Day.minimum.date...model.today.date, displayedComponents: .date)
                    VStack(spacing: 20) {
                        HStack(alignment: .firstTextBaseline) {
                            TextField("0.0", text: $kilograms)
                                .font(.system(size: 58, weight: .bold, design: .rounded))
                                .keyboardType(.decimalPad).multilineTextAlignment(.center)
                                .focused($editing)
                                .minimumScaleFactor(0.5)
                                .accessibilityLabel("体重，公斤").accessibilityIdentifier("weight.input")
                                .frame(maxWidth: 215)
                            Text("kg").font(.title2.weight(.medium))
                        }
                        HStack(spacing: 24) {
                            IconButton(icon: "minus", title: "减 0.1 公斤") { nudge(-0.1) }
                                .disabled(parsed == nil && model.diary.latest(through: day) == nil)
                            Text("0.1 kg").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                            IconButton(icon: "plus", title: "加 0.1 公斤") { nudge(0.1) }
                                .disabled(parsed == nil && model.diary.latest(through: day) == nil)
                        }
                        if let previous {
                            Text("原记录 \(previous.oneDecimal) kg · 每日保留一个值")
                        } else if let last = model.diary.latest(through: day) {
                            Button("沿用 \(last.day.label)的 \(last.kg.oneDecimal) kg") {
                                kilograms = last.kg.oneDecimal
                            }
                        } else { Text("记录到 0.1 kg，之后可以修改。") }
                    }
                    .font(.footnote)
                    .frame(maxWidth: .infinity).padding(.vertical, 12).card()
                    if parsed == nil && !kilograms.trimmed.isEmpty {
                        Text("支持 15 到 500 公斤，请检查单位。").foregroundStyle(.red).font(.footnote)
                    }
                    Button("保存体重") {
                        if previous == nil { save(parsed) } else { confirmReplace = true }
                    }
                    .buttonStyle(SunnyButton())
                    .disabled(parsed == nil || parsed == previous || finished)
                    .accessibilityIdentifier("weight.save")
                    if previous != nil {
                        Button("删除这天的体重", role: .destructive) { confirmDelete = true }
                    }
                }
                .padding(22)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { Daylight() }
            .navigationTitle("记体重").navigationBarTitleDisplayMode(.inline)
            .toolbar { SheetHeader(title: "取消") }
            .alert("更新 \(day.label)的体重？", isPresented: $confirmReplace) {
                Button("更新") { save(parsed) }
                Button("取消", role: .cancel) {}
            } message: {
                Text("\(previous?.oneDecimal ?? "") kg → \(parsed?.oneDecimal ?? "") kg")
            }
            .alert("删除 \(day.label)的体重？", isPresented: $confirmDelete) {
                Button("删除", role: .destructive) { save(nil) }
                Button("取消", role: .cancel) {}
            } message: { Text("只移除本次称重，计划起点保留。") }
            .savingError($problem)
        }
        .disabled(model.isSaving)
        .interactiveDismissDisabled(model.isSaving)
    }

    private func nudge(_ value: Double) {
        guard let start = parsed ?? model.diary.latest(through: day)?.kg else { return }
        kilograms = max(15, min(500, start + value)).oneDecimal
        editing = false
    }

    private func save(_ value: Double?) {
        guard !finished else { return }
        model.save(report: $problem, edit: { $0.weigh(value, on: day) }) {
            finished = true
            if model.tab == .today || model.tab == .journal { model.day = day }
            dismiss()
        }
    }
}

struct WaterEditor: View {
    @EnvironmentObject private var model: LightDayModel
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lightday.waterReference") private var target = 0
    let day: Day
    @State private var input = "250"
    @State private var toDelete: Drink?
    @State private var error: String?
    @State private var entryID = UUID()
    @State private var finished = false

    private var amount: Int? { Int(input.trimmed).flatMap { (1...3000).contains($0) ? $0 : nil } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    let total = model.diary.water(day)
                    LabeledContent(day.fullLabel, value: "\(total) ml")
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(day.fullLabel)饮水量")
                        .accessibilityValue("\(String(total)) 毫升")
                        .accessibilityIdentifier("water.total")
                    HStack(spacing: 8) {
                        ForEach([150, 250, 350, 500], id: \.self) { ml in
                            Button { input = String(ml) } label: {
                                Text(verbatim: String(ml)).font(.body.bold()).lineLimit(1).minimumScaleFactor(0.6)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(ml == amount ? Palette.sky.opacity(0.15) : Palette.input, in: Capsule())
                            }
                            .buttonStyle(.plain).accessibilityLabel("\(ml) 毫升")
                        }
                    }
                    HStack {
                        Text("这次喝了")
                        TextField("毫升", text: $input).keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing).accessibilityLabel("饮水毫升数")
                        Text("ml").foregroundStyle(.secondary)
                    }
                    Button("记下这杯") { add() }
                        .buttonStyle(SunnyButton()).disabled(amount == nil || finished)
                        .accessibilityIdentifier("water.save")
                } footer: {
                    Text("每次可记录 1 到 3000 毫升。")
                }
                Section {
                    Stepper(target == 0 ? "不设置目标" : "每日 \(String(target)) ml", value: $target, in: 0...6000, step: 100)
                } header: { Text("每日饮水目标（可选）") }
                footer: { Text("按自己的需要设置。调到 0 可关闭，设置会应用到所有日期的饮水视图。") }
                let cups = model.diary.drinks.filter { $0.day == day }
                if !cups.isEmpty {
                    Section("当日记录") {
                        ForEach(cups.reversed()) { cup in
                            HStack {
                                Label("\(String(cup.ml)) ml", systemImage: "drop.fill")
                                Spacer()
                                Button(role: .destructive) { toDelete = cup } label: {
                                    Image(systemName: "trash").frame(width: 44, height: 44)
                                }
                                .buttonStyle(.borderless).accessibilityLabel("删除 \(cup.ml) 毫升记录")
                                .accessibilityIdentifier("water.delete")
                            }
                        }
                    }
                }
            }
            .navigationTitle("记饮水").navigationBarTitleDisplayMode(.inline)
            .toolbar { SheetHeader() }
            .alert("删除这杯饮水？", isPresented: Binding(
                get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }
            ), presenting: toDelete) { cup in
                Button("删除", role: .destructive) {
                    model.save(report: $error, edit: { $0.removeDrink(cup.id) })
                }
                Button("取消", role: .cancel) {}
            } message: { cup in Text("\(day.label) · \(cup.ml) ml") }
            .savingError($error)
        }
        .disabled(model.isSaving)
        .interactiveDismissDisabled(model.isSaving)
    }

    private func add() {
        guard let amount, !finished else { return }
        model.save(report: $error, edit: { $0.log(Drink(id: entryID, day: day, ml: amount)) }) {
            finished = true
            dismiss()
        }
    }
}
