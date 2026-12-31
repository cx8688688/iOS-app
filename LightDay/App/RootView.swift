import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: LightDayModel
    @StateObject private var health = ActiveEnergy()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var selector
    @State private var showingActions = false
    @State private var quickDrinkCount = 0

    private var contextDay: Day {
        model.tab == .today || model.tab == .journal ? model.day : model.today
    }

    var body: some View {
        ZStack {
            Daylight()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    header
                    if model.tab == .today {
                        HomePlan()
                        dailyHeading
                    }
                    if model.tab == .today || model.tab == .journal {
                        DateStrip()
                    }
                    switch model.tab {
                    case .today: TodayView()
                    case .journal: JournalView()
                    case .trends: TrendsView()
                    case .plan: PlanView()
                    }
                }
                .pageSpacing()
            }
            .id(model.tab)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom, spacing: 0) { dock }
        }
        .foregroundStyle(Color.primary)
        .sheet(item: $model.editor) { item in
            switch item {
            case .meal(let meal, let ai):
                MealEditor(meal: meal, showRecognition: ai, existing: model.diary.meals.contains { $0.id == meal.id })
            case .weight(let day): WeightEditor(day: day, value: model.diary.weight(day))
            case .water(let day): WaterEditor(day: day)
            case .mood(let day): MoodEditor(day: day)
            case .bodyCheck(let day): BodyCheckEditor(day: day, saved: model.diary.bodyCheck(day))
            case .plan: PlanEditor(diary: model.diary, today: model.today)
            case .menu: MenuPlanner(today: model.today)
            case .day: CalendarPicker()
            case .settings: SettingsView()
            case .energy: EnergyDetails()
            }
        }
        .confirmationDialog("记录 \(contextDay.label)", isPresented: $showingActions, titleVisibility: .visible) {
            let nextMeal = model.diary.nextMealType(on: contextDay)
            let nextUnlogged = !model.diary.entries(contextDay).contains { $0.type == nextMeal }
            Button("智能记餐 · \(nextMeal.title)（照片或文字）") { model.openMeal(type: nextMeal, ai: true) }
            Button("手动记\(nextMeal.title)") { model.openMeal(type: nextMeal) }
            if contextDay == model.today, nextUnlogged,
               let entry = model.diary.menuEntry(nextMeal, weekday: contextDay.weekday) {
                Button("按餐单记\(nextMeal.title) · \(Int(entry.recipe.kcal.rounded())) 千卡") {
                    model.editor = .meal(entry.draft(on: contextDay), ai: false)
                }
            } else if nextUnlogged, let prev = model.diary.previousMeal(nextMeal, before: contextDay) {
                Button("同上次\(nextMeal.title) · \(Int(prev.kcal.rounded())) 千卡") {
                    model.editor = .meal(prev.repeated(on: contextDay), ai: false)
                }
            }
            Button("快速喝一杯 · +250 ml") {
                quickDrinkCount += 1
                model.quickDrink(250, on: contextDay)
            }
            Button("记饮水（自定义）") { model.editor = .water(contextDay) }
            Button("记体重") { model.editor = .weight(contextDay) }
            Button("取消", role: .cancel) {}
        }
        .sensoryFeedback(.impact(weight: .light), trigger: quickDrinkCount)
        .savingError($model.actionError)
        .task(id: "\(model.day.iso)-\(model.refreshToken)") { await health.refresh(day: model.day) }
        .environmentObject(health)
    }

    private var header: some View {
        HStack(spacing: 10) {
            if model.tab == .today {
                Text("我的计划").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button { model.openMeal(ai: true) } label: {
                    ViewThatFits(in: .horizontal) {
                        Label("智能记餐", systemImage: "sparkles")
                            .font(.subheadline.bold()).fixedSize().padding(.horizontal, 14)
                        Label("记餐", systemImage: "sparkles")
                            .font(.subheadline.bold()).fixedSize().padding(.horizontal, 10)
                        Image(systemName: "sparkles").font(.headline)
                    }
                    .frame(minWidth: 44, minHeight: 44)
                    .liquid(interactive: true)
                }
                .buttonStyle(PoisePressStyle(scale: 0.95))
                .accessibilityLabel("智能记餐，拍照或输入文字")
                .accessibilityIdentifier("home.recognize")
            } else if model.tab == .journal {
                Button { model.editor = .day } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text(model.tab.rawValue).font(.largeTitle.bold())
                            Image(systemName: "chevron.down").font(.subheadline.bold()).foregroundStyle(.secondary)
                        }
                        Text("\(model.day.iso.replacingOccurrences(of: "-", with: "."))  ·  星期\(model.day.weekdayName)")
                            .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("选择日期，\(model.day.fullLabel)")
                .accessibilityIdentifier("date.open")
                Spacer()
                if model.day != model.today {
                    Button("今天") { model.day = model.today }
                        .font(.subheadline.bold()).padding(.horizontal, 14)
                        .frame(minHeight: 44).liquid(interactive: true)
                        .buttonStyle(.plain)
                } else {
                    IconButton(icon: "sparkles", title: "智能记餐") { model.openMeal(ai: true) }
                }
            } else {
                Text(model.tab.rawValue).font(.largeTitle.bold())
                Spacer()
            }
            IconButton(icon: "slider.horizontal.3", title: "设置") { model.editor = .settings }
        }
        .padding(.horizontal, 3)
    }

    private var dailyHeading: some View {
        HStack(spacing: 8) {
            Button { model.editor = .day } label: {
                HStack(spacing: 7) {
                    Text(model.day == model.today ? "今天" : model.day.label).font(.title2.bold())
                    Image(systemName: "chevron.down").font(.footnote.bold()).foregroundStyle(.secondary)
                    if model.day == model.today {
                        Text("\(model.day.label) · 周\(model.day.weekdayName)")
                            .font(.subheadline).foregroundStyle(.secondary)
                    } else if model.day.year != model.today.year {
                        Text("\(String(model.day.year))年").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("选择日期，\(model.day.fullLabel)")
            .accessibilityIdentifier("date.open")
            Spacer(minLength: 0)
            if model.day != model.today {
                Button("回到今天") { model.day = model.today }
                    .font(.footnote.bold()).padding(.horizontal, 12)
                    .frame(minHeight: 44).liquid(interactive: true).buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 3)
        .padding(.vertical, -6)
    }

    private var dock: some View {
        HStack(spacing: 12) {
            HStack(spacing: 0) {
                ForEach(SectionTab.allCases) { tab in
                    let selected = model.tab == tab
                    Button {
                        withAnimation(reduceMotion ? nil : .snappy(duration: 0.32)) {
                            model.tab = tab
                        }
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: tab.icon).font(.system(size: 19, weight: .semibold))
                            Text(tab.rawValue).font(.caption2.bold()).lineLimit(1).minimumScaleFactor(0.75)
                        }
                        .frame(maxWidth: .infinity, minHeight: 51)
                        .foregroundStyle(selected ? Color.primary : Color.secondary)
                        .background {
                            if selected {
                                Capsule().fill(Color.primary.opacity(0.09))
                                    .matchedGeometryEffect(id: "selected", in: selector)
                            }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("tab.\(tab.rawValue)")
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .padding(5)
            .liquid()

            Button { showingActions = true } label: {
                Image(systemName: "plus").font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 60, height: 60)
                    .liquid(Palette.sun, interactive: true)
            }
            .buttonStyle(PoisePressStyle(scale: 0.92))
            .accessibilityLabel("快速记录")
            .accessibilityIdentifier("quick.add")
        }
        .sensoryFeedback(.selection, trigger: model.tab)
        .sensoryFeedback(.impact(weight: .light), trigger: showingActions)
        .frame(maxWidth: 520)
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
    }
}

private struct DateStrip: View {
    @EnvironmentObject private var model: LightDayModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var highlight

    private var week: [Day] {
        let offset = max(0, model.day.distance(to: model.today)) / 7
        return model.today.adding(-7 * offset).trailing(7)
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(week) { date in
                let selected = date == model.day
                let hasEntry = model.diary.hasEntry(date)
                Button {
                    withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { model.day = date }
                } label: {
                    VStack(spacing: 5) {
                        Text(date.weekdayName).font(.caption.weight(.medium))
                            .foregroundStyle(selected ? Palette.ink.opacity(0.72) : Color.secondary)
                        Text("\(date.day)").font(.system(.body, design: .rounded, weight: .bold))
                            .foregroundStyle(selected ? Palette.ink : Color.primary)
                        Circle().fill(hasEntry ? (selected ? Palette.ink : Palette.mint) : Color.clear)
                            .frame(width: 5, height: 5)
                    }
                    .frame(maxWidth: .infinity, minHeight: 63)
                    .background {
                        if selected {
                            Capsule().fill(Palette.sun.gradient)
                                .matchedGeometryEffect(id: "selectedDate", in: highlight)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(date.fullLabel)\(hasEntry ? "，有记录" : "")")
                .accessibilityIdentifier("date.offset.\(date.distance(to: model.today))")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .sensoryFeedback(.selection, trigger: model.day)
    }
}

private struct CalendarPicker: View {
    @EnvironmentObject private var model: LightDayModel
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            VStack {
                DatePicker("选择日期", selection: Binding(
                    get: { model.day.date },
                    set: { model.day = Day($0); dismiss() }
                ), in: Day.minimum.date...model.today.date, displayedComponents: .date)
                .datePickerStyle(.graphical)
                Button("回到今天") { model.day = model.today; dismiss() }
                    .buttonStyle(SunnyButton())
            }
            .padding()
            .navigationTitle("选择日期")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { SheetHeader() }
        }
        .presentationDetents([.large])
    }
}
