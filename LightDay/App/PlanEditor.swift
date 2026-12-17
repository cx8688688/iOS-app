import SwiftUI

struct PlanEditor: View {
    @EnvironmentObject private var model: LightDayModel
    @Environment(\.dismiss) private var dismiss
    let today: Day
    private let changing: Bool
    @State private var sex: Sex?
    @State private var age: String
    @State private var height: String
    @State private var current: String
    @State private var goal: String
    @State private var weeks: Int
    @State private var activity: Activity
    @State private var habits: Set<Habit>
    @State private var walkingDays: Set<Int>
    @State private var eligible = false
    @State private var confirm = false
    @State private var finished = false
    @State private var problem: String?
    @FocusState private var activeField: String?

    init(diary: Diary, today: Day) {
        self.today = today
        let active = diary.schedule(today)?.plan
        changing = active != nil
        _sex = State(initialValue: active?.sex)
        _age = State(initialValue: active.map { String($0.age) } ?? "")
        _height = State(initialValue: active?.height.compact ?? "")
        _current = State(initialValue: diary.latest(through: today)?.kg.oneDecimal ?? active?.startingKg.oneDecimal ?? "")
        _goal = State(initialValue: active?.goalKg.oneDecimal ?? "")
        _weeks = State(initialValue: active?.weeks ?? 12)
        _activity = State(initialValue: active?.activity ?? .light)
        _habits = State(initialValue: Set(active?.habits ?? [.vegetables, .walk]))
        _walkingDays = State(initialValue: active?.walkingDays ?? [0, 2, 4, 6])
    }

    private var candidate: WeightPlan? {
        guard let sex, let age = Int(age.trimmed), let height = height.decimal,
              let start = current.decimal, let target = goal.decimal else { return nil }
        return WeightPlan(sex: sex, age: age, height: height, startingKg: (start * 10).rounded() / 10,
                          goalKg: (target * 10).rounded() / 10, weeks: weeks, activity: activity,
                          habits: Habit.allCases.filter { habits.contains($0) }, walkingDays: walkingDays)
    }

    private var replacesWeight: Bool {
        guard let previous = model.diary.weight(today), let plan = candidate else { return false }
        return previous != plan.startingKg
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("公式性别", selection: $sex) {
                        Text("请选择").tag(Sex?.none)
                        ForEach(Sex.allCases, id: \.self) { item in Text(item.rawValue).tag(Optional(item)) }
                    }
                    .accessibilityIdentifier("plan.sex")
                    field("年龄", value: $age, unit: "岁", whole: true)
                    field("身高", value: $height, unit: "cm")
                    Picker("日常活动", selection: $activity) {
                        ForEach(Activity.allCases, id: \.self) { item in Text(item.rawValue).tag(item) }
                    }
                } header: { Text("身体资料") }
                footer: { Text("按平时的平均活动量选择。性别仅用于估算静息消耗，资料不会发送给识别服务。") }

                Section {
                    field("当前体重", value: $current, unit: "kg")
                    field("目标体重", value: $goal, unit: "kg")
                    Stepper("复盘周期 \(weeks) 周", value: $weeks, in: 2...52)
                } header: { Text("阶段目标") }
                footer: {
                    Text("体重按 0.1 kg 保存。启用时会同步记录今天的体重。复盘日期用于回顾变化，实际减重速度因人而异。")
                }

                Section {
                    Button {
                        activeField = nil
                        eligible.toggle()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: eligible ? "checkmark.circle.fill" : "circle")
                                .font(.title2).foregroundStyle(eligible ? Palette.mint : Color.secondary)
                                .accessibilityHidden(true)
                            Text("我已成年，且不在下列特殊情况中")
                                .multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityValue(eligible ? "已确认" : "未确认")
                    .accessibilityAddTraits(eligible ? .isSelected : [])
                    .accessibilityIdentifier("plan.eligible")
                    NavigationLink("查看计算方法") { CalculationGuide() }
                } footer: {
                    Text("孕期、哺乳期、有进食障碍史或正接受专业饮食指导时，请先咨询专业人员，可使用单纯记录模式。")
                }

                if let candidate {
                    Section("本机估算") {
                        if let warning = candidate.validation {
                            Text(warning).foregroundStyle(.red)
                        } else if !eligible {
                            Text("确认适用范围后可预览计划。").foregroundStyle(.secondary)
                        } else if let ref = candidate.estimate() {
                            Text("\(String(ref.total)) 千卡 / 天")
                                .font(.system(.title2, design: .rounded, weight: .bold))
                            LabeledContent("估计日常消耗", value: "\(String(ref.baseline)) 千卡")
                            LabeledContent("每日调整", value: "−\(ref.adjustment) 千卡")
                            LabeledContent("复盘日", value: today.adding(weeks * 7).fullLabel)
                            if ref.limited { Text("估算缺口已收窄，达到目标可能需要更长时间。").font(.footnote) }
                        } else {
                            Text("当前参数下无法给出合适的自动参考值。可继续记录，或咨询营养专业人员。")
                        }
                    }
                }

                Section {
                    ForEach(Habit.allCases) { habit in
                        Toggle(isOn: Binding(
                            get: { habits.contains(habit) },
                            set: { selected in
                                if selected { habits.insert(habit) } else { habits.remove(habit) }
                            }
                        )) { Label(habit.rawValue, systemImage: habit.symbol) }
                        .tint(Palette.mint)
                    }
                    if habits.contains(.walk) {
                        VStack(alignment: .leading) {
                            Text("每周哪几天散步").font(.footnote)
                            WeekPlan(days: $walkingDays)
                        }
                    }
                } header: { Text("想坚持的小事（可选）") }
                footer: { Text("散步按勾选的星期安排，其他习惯每天都可打卡。") }

                Section {
                    Button(changing ? "确认调整计划" : "启用计划") {
                        if changing || replacesWeight { confirm = true } else { save() }
                    }
                    .buttonStyle(SunnyButton())
                    .disabled(!eligible || candidate?.estimate() == nil || finished)
                    .accessibilityIdentifier("plan.save")
                } footer: {
                    if candidate == nil { Text("请完整填写身体资料与目标，数字中不要加单位。") }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(changing ? "调整计划" : "制定减重计划")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetHeader(title: "取消")
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") { activeField = nil }
                        .accessibilityIdentifier("plan.keyboard.done")
                }
            }
            .alert("从今天启用新计划？", isPresented: $confirm) {
                Button("确认启用") { save() }
                Button("取消", role: .cancel) {}
            } message: {
                if replacesWeight {
                    Text("将把今天的体重更新为 \(candidate?.startingKg.oneDecimal ?? "") kg。新周期从今天开始，以往日期的记录保留。")
                } else {
                    Text("新周期从今天开始。今天的安排会更新，以往日期的计划与记录保留。")
                }
            }
            .savingError($problem)
        }
        .disabled(model.isSaving)
        .interactiveDismissDisabled(model.isSaving)
    }

    private func field(_ title: String, value: Binding<String>, unit: String, whole: Bool = false) -> some View {
        HStack {
            Text(title)
            TextField("填写", text: value).keyboardType(whole ? .numberPad : .decimalPad)
                .focused($activeField, equals: title)
                .multilineTextAlignment(.trailing).accessibilityLabel(title)
            Text(unit).foregroundStyle(.secondary)
        }
    }

    private func save() {
        guard !finished, eligible, let candidate, candidate.estimate() != nil else { return }
        guard today == Day() else { problem = "日期已变化，请关闭后重新打开计划。"; return }
        model.save(report: $problem, edit: {
            $0.setPlan(candidate, on: today)
            $0.weigh(candidate.startingKg, on: today)
        }) {
            model.day = today
            finished = true
            dismiss()
        }
    }
}
