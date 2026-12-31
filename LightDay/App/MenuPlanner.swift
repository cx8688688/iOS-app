import SwiftUI

struct MenuPlanner: View {
    @EnvironmentObject private var model: LightDayModel
    @State private var weekday: Int
    @State private var editing: MenuEntry?
    @State private var confirmCopyWorkdays = false
    @State private var copiedFeedback = 0
    @State private var problem: String?

    init(today: Day) {
        _weekday = State(initialValue: today.weekday)
    }

    private var dayEntries: [MenuEntry] {
        model.diary.weeklyMenu.filter { $0.weekday == weekday }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("把常吃的一餐安排到每周固定的一天。当天可以修改份量，确认后才计入摄入。")
                        .font(.subheadline).foregroundStyle(.secondary)
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { index in
                            let label = Day.weekdayNames[index]
                            let planned = model.diary.weeklyMenu.contains { $0.weekday == index }
                            Button { weekday = index } label: {
                                VStack(spacing: 5) {
                                    Text(label).font(.body.bold())
                                    Circle().fill(planned ? Palette.mint : Color.clear).frame(width: 5, height: 5)
                                }
                                .frame(maxWidth: .infinity, minHeight: 54)
                                .foregroundStyle(weekday == index ? Palette.ink : Color.primary)
                                .background(weekday == index ? Palette.sun : Color.clear, in: Capsule())
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("周\(label)\(planned ? "，有安排" : "")")
                            .accessibilityAddTraits(weekday == index ? .isSelected : [])
                        }
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    VStack(spacing: 0) {
                        ForEach(MealType.allCases) { type in
                            let saved = model.diary.menuEntry(type, weekday: weekday)
                            if type != .breakfast { Divider() }
                            Button {
                                editing = saved ?? MenuEntry(weekday: weekday, recipe: .new(day: model.today, type: type))
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: type.symbol).foregroundStyle(type.color)
                                        .frame(width: 41, height: 41).background(type.color.opacity(0.13), in: Circle())
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(type.title).font(.headline)
                                        Text(verbatim: saved?.recipe.summary ?? "点按安排").lineLimit(2)
                                            .font(.footnote).foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 4)
                                    if let saved {
                                        Text("\(Int(saved.recipe.kcal.rounded())) 千卡")
                                            .font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                                    }
                                    Image(systemName: saved == nil ? "plus" : "chevron.right")
                                        .foregroundStyle(.secondary)
                                }
                                .frame(minHeight: 76).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("menu.edit.\(type.rawValue)")
                        }
                    }
                    .card(14)
                    if !dayEntries.isEmpty {
                        Button { confirmCopyWorkdays = true } label: {
                            Label("将周\(Day.weekdayNames[weekday])餐单复制到工作日（周一至周五）", systemImage: "doc.on.doc")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 46)
                                .background(Palette.input, in: Capsule())
                        }
                        .buttonStyle(PoisePressStyle(scale: 0.98))
                        .accessibilityIdentifier("menu.copy.workdays")
                    }
                    Text("支持从常用食物里复用最近整餐，也可在饮食页长按已记餐食设为餐单。调整餐单不会修改过去的日记，也不会自动重复记餐。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .pageSpacing()
            }
            .background { Daylight() }
            .navigationTitle("每周餐单").navigationBarTitleDisplayMode(.inline)
            .toolbar { SheetHeader() }
            .sheet(item: $editing) { item in
                MealEditor(meal: item.recipe, showRecognition: false,
                           existing: !item.recipe.foods.isEmpty, templateDay: item.weekday)
            }
            .alert("复制到周一至周五？", isPresented: $confirmCopyWorkdays) {
                Button("确认复制") {
                    model.save(report: $problem, edit: {
                        $0.copyMenu(from: weekday, to: [0, 1, 2, 3, 4])
                    }) {
                        copiedFeedback += 1
                    }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("将把周\(Day.weekdayNames[weekday])已安排的 \(dayEntries.count) 个餐次复制到周一至周五，同餐次旧餐单会被替换，不影响历史日记。")
            }
            .savingError($problem)
            .sensoryFeedback(.selection, trigger: weekday)
            .sensoryFeedback(.success, trigger: copiedFeedback)
        }
    }
}
