import SwiftUI

struct MenuPlanner: View {
    @EnvironmentObject private var model: LightDayModel
    @State private var weekday: Int
    @State private var editing: MenuEntry?

    init(today: Day) {
        _weekday = State(initialValue: today.weekday)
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
                                    Spacer()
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
                    Text("支持从常用食物里复用最近整餐。调整餐单不会修改过去的日记，也不会自动重复记餐。")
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
        }
    }
}
