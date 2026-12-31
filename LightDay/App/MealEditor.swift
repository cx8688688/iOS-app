import SwiftUI

struct MealEditor: View {
    @EnvironmentObject private var model: LightDayModel
    @Environment(\.dismiss) private var dismiss
    private let original: Meal
    private let existing: Bool
    private let templateDay: Int?
    @State private var draft: Meal
    @State private var rows: [FoodRow]
    @State private var showingLibrary = false
    @State private var showingAI: Bool
    @State private var confirmDelete = false
    @State private var discard = false
    @State private var problem: String?
    @State private var finished = false

    init(meal: Meal, showRecognition: Bool, existing: Bool, templateDay: Int? = nil) {
        original = meal
        self.existing = existing
        self.templateDay = templateDay
        _draft = State(initialValue: meal)
        _rows = State(initialValue: meal.foods.isEmpty ? [FoodRow()] : meal.foods.map(FoodRow.init))
        _showingAI = State(initialValue: showRecognition)
    }

    private var editingMenu: Bool { templateDay != nil }
    private var title: String {
        if let templateDay { return "每周\(Day.weekdayNames[templateDay]) · \(original.type.title)" }
        if existing { return "编辑用餐" }
        if original.menuID == nil && !original.foods.isEmpty { return "核对上次餐食" }
        return original.menuID == nil ? "记一餐" : "核对今天这餐"
    }

    private var edited: Meal? {
        var result = draft
        if result.day != original.day || result.type != original.type { result.menuID = nil }
        result.foods = rows.compactMap(\.food)
        guard result.foods.count == rows.count, result.valid else { return nil }
        return result
    }

    private var changed: Bool {
        if !original.foods.isEmpty { return edited != original }
        return rows.contains { !$0.empty } || !draft.note.isEmpty || !draft.sourceText.isEmpty
    }

    private var time: Binding<Date> {
        Binding(
            get: {
                Day.calendar.date(bySettingHour: draft.minute / 60, minute: draft.minute % 60, second: 0,
                                  of: draft.day.date) ?? draft.day.date
            },
            set: { date in
                draft.day = min(Day(date), model.today)
                draft.minute = Day.calendar.component(.hour, from: date) * 60 + Day.calendar.component(.minute, from: date)
            }
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    mealHeader
                    if !draft.uncertainties.isEmpty || !draft.sourceText.isEmpty { source }
                    ForEach($rows) { $row in
                        FoodRowEditor(row: $row, removable: rows.count > 1) { id in
                            rows.removeAll { $0.id == id }
                        }
                    }
                    Button { rows.append(FoodRow()) } label: {
                        Label("再加一种食物", systemImage: "plus.circle")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .disabled(rows.count >= 40)
                    TextField("备注（可选）", text: $draft.note, axis: .vertical)
                        .lineLimit(1...5).accessibilityLabel("用餐备注").card()
                    if draft.note.count > 500 {
                        Text("备注最多 500 字。").font(.footnote).foregroundStyle(.red)
                    }
                    if existing {
                        Button(editingMenu ? "移出每周餐单" : "删除这餐", role: .destructive) { confirmDelete = true }
                            .frame(maxWidth: .infinity, minHeight: 44).accessibilityIdentifier("meal.delete")
                    }
                }
                .pageSpacing()
            }
            .scrollDismissesKeyboard(.interactively)
            .background { Daylight() }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { if changed { discard = true } else { dismiss() } }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 6) {
                    if rows.contains(where: { $0.food == nil }) {
                        Text("每项都需填写名称与千卡数。").font(.caption).foregroundStyle(.secondary)
                    } else if edited == nil {
                        Text("请核对总热量和备注长度。").font(.caption).foregroundStyle(.red)
                    } else if let edited, let macroSummary = macroCaption(for: edited) {
                        Text(verbatim: macroSummary)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        if let result = edited { commit(result) }
                    } label: {
                        HStack {
                            Text(editingMenu ? "保存到每周餐单" : (existing ? "保存修改" : "确认保存这餐"))
                            if let edited {
                                Text("·  \(String(Int(edited.kcal.rounded()))) 千卡")
                                    .monospacedDigit()
                                    .contentTransition(.numericText())
                            }
                        }
                    }
                    .disabled(edited == nil || finished)
                    .buttonStyle(SunnyButton()).accessibilityIdentifier("meal.save")
                }
                .padding(.horizontal, 20).padding(.vertical, 8).background(.regularMaterial)
            }
            .sheet(isPresented: $showingLibrary) {
                LibraryPicker(history: model.diary.meals) { _ = append($0) }
            }
            .sheet(isPresented: $showingAI) {
                RecognitionView(available: 40 - rows.filter { !$0.empty }.count,
                                destination: editingMenu ? title : "\(draft.day == model.today ? "今天" : draft.day.fullLabel) · \(draft.type.title)") { estimate, text in
                    guard append(estimate.foods) else { return }
                    let combinedSource = [draft.sourceText.trimmed, text.trimmed].filter { !$0.isEmpty }.joined(separator: "；")
                    draft.sourceText = String(combinedSource.prefix(2_000))
                    draft.uncertainties = Array((draft.uncertainties + estimate.warnings).prefix(40))
                }
            }
            .alert(editingMenu ? "从每周餐单移除？" : "删除这餐？", isPresented: $confirmDelete) {
                Button("删除", role: .destructive) { commit(nil) }
                Button("取消", role: .cancel) {}
            } message: {
                if editingMenu { Text("已记入日记的餐食会保留。") }
                else { Text("\(original.day.label) \(original.type.title) · \(original.summary)") }
            }
            .alert("放弃未保存的编辑？", isPresented: $discard) {
                Button("放弃", role: .destructive) { dismiss() }
                Button("继续编辑", role: .cancel) {}
            }
            .interactiveDismissDisabled(changed || model.isSaving)
            .savingError($problem)
        }
        .disabled(model.isSaving)
    }

    private var mealHeader: some View {
        VStack(spacing: 12) {
            if editingMenu {
                Label("仅保存到餐单，不计入日记。", systemImage: "calendar")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else {
                Picker("餐次", selection: $draft.type) {
                    ForEach(MealType.allCases) { item in Text(item.title).tag(item) }
                }
                .pickerStyle(.segmented)
                DatePicker("用餐时间", selection: time,
                           in: Day.calendar.startOfDay(for: Day.minimum.date)...Date(),
                           displayedComponents: [.date, .hourAndMinute])
            }
            HStack {
                Button { showingLibrary = true } label: {
                    Label("常用食物", systemImage: "magnifyingglass")
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Palette.input, in: Capsule())
                }
                .accessibilityIdentifier("library.open")
                .disabled(rows.count >= 40)
                Button { showingAI = true } label: {
                    Label("智能记餐", systemImage: "sparkles")
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Palette.sun, in: Capsule()).foregroundStyle(Palette.ink)
                }
                .accessibilityLabel("照片或文字估算")
                .accessibilityIdentifier("meal.recognize")
                .disabled(rows.count >= 40)
            }
            .buttonStyle(PoisePressStyle(scale: 0.97)).font(.subheadline.bold())
        }
        .card(14)
    }

    private var source: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("核对估算", systemImage: "sparkles").font(.headline)
            Text("份量和用油可能有偏差。用倍数调整会换算热量和营养素，只改份量文字时需要自行核对。")
            ForEach(Array(draft.uncertainties.enumerated()), id: \.offset) { item in
                Text(verbatim: "· " + item.element)
            }
            if !draft.sourceText.isEmpty {
                DisclosureGroup("原始描述") {
                    Text(verbatim: draft.sourceText).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .font(.footnote)
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.sun.opacity(0.18), in: RoundedRectangle(cornerRadius: 22))
    }

    private func macroCaption(for meal: Meal) -> String? {
        let n = Nutrients([meal])
        var parts: [String] = []
        if let p = n.amount(\.protein) { parts.append("蛋白 \(p.compact)g") }
        if let c = n.amount(\.carbs) { parts.append("碳水 \(c.compact)g") }
        if let f = n.amount(\.fat) { parts.append("脂肪 \(f.compact)g") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func append(_ foods: [Food]) -> Bool {
        let existing = rows.filter { !$0.empty }
        guard existing.count + foods.count <= 40 else { problem = "每餐最多记录 40 项。请减少食物后重试。"; return false }
        rows = existing + foods.map { item in
            var row = FoodRow(item)
            row.id = UUID()
            return row
        }
        return true
    }

    private func commit(_ value: Meal?) {
        guard !finished else { return }
        model.save(report: $problem, edit: {
            if let templateDay {
                if let value { $0.scheduleMeal(MenuEntry(weekday: templateDay, recipe: value)) }
                else { $0.unscheduleMeal(original.id) }
            } else if let value { $0.set(value) }
            else { $0.removeMeal(original.id) }
        }) {
            finished = true
            if !editingMenu {
                model.day = value?.day ?? original.day
                if model.tab != .today && model.tab != .journal { model.tab = .journal }
            }
            dismiss()
        }
    }
}

private struct FoodRowEditor: View {
    @Binding var row: FoodRow
    let removable: Bool
    let remove: (UUID) -> Void
    @State private var scaleFeedback = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("食物名称", text: $row.name)
                    .accessibilityLabel("食物名称").accessibilityIdentifier("food.name")
                if removable {
                    Button(role: .destructive) { remove(row.id) } label: {
                        Image(systemName: "minus.circle").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("移除\(row.name)")
                }
            }
            HStack {
                TextField("份量（可选）", text: $row.portion).accessibilityLabel("份量")
                TextField("热量", text: $row.kcal).keyboardType(.decimalPad)
                    .frame(maxWidth: 95).accessibilityLabel("热量，千卡").accessibilityIdentifier("food.kcal")
                Text("千卡").font(.footnote)
            }
            if row.original != nil {
                VStack(alignment: .leading, spacing: 6) {
                    Text("按原份量微调").font(.caption).foregroundStyle(.secondary)
                    HStack(spacing: 6) {
                        ForEach(FoodRow.scaleFactors, id: \.self) { factor in
                            let active = row.currentScale == factor
                            Button {
                                scaleFeedback += 1
                                row.scale(factor)
                            } label: {
                                Text("×\(factor.compact)")
                                    .font(.caption.bold().monospacedDigit())
                                    .frame(maxWidth: .infinity, minHeight: 34)
                                    .foregroundStyle(active ? Palette.ink : .primary)
                                    .background(active ? Palette.sun : Palette.input, in: Capsule())
                            }
                            .buttonStyle(PoisePressStyle(scale: 0.94))
                            .accessibilityLabel("原份量乘以 \(factor.compact)")
                            .accessibilityAddTraits(active ? .isSelected : [])
                        }
                    }
                }
                .sensoryFeedback(.selection, trigger: scaleFeedback)
            }
            DisclosureGroup("营养素（克，可选）") {
                ViewThatFits(in: .horizontal) {
                    HStack { macros }.fixedSize(horizontal: true, vertical: false)
                    VStack { macros }
                }
                .padding(.top, 5)
            }
            .font(.subheadline)
            if row.food == nil && !row.empty {
                Text("请检查名称和数字，份量可留空。热量限 0 至 10000 千卡，各项营养素限 0 至 2000 克。")
                    .font(.footnote).foregroundStyle(.red)
            }
        }
        .textFieldStyle(.roundedBorder).card(16)
    }

    @ViewBuilder private var macros: some View {
        macro("蛋白质", $row.protein)
        macro("碳水", $row.carbs)
        macro("脂肪", $row.fat)
    }

    private func macro(_ label: String, _ value: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.footnote)
            TextField("克", text: value).keyboardType(.decimalPad)
                .frame(minWidth: 75).accessibilityLabel("\(label)，克")
        }
    }
}

struct LibraryPicker: View {
    @Environment(\.dismiss) private var dismiss
    let history: [Meal]
    let choose: ([Food]) -> Void
    @State private var search = ""
    @State private var ingredient: Ingredient?
    @State private var selected: Food?
    @State private var keepBrowsing = false
    @State private var addedCount = 0
    @State private var addedFeedback = 0
    @State private var gramFeedback = 0
    @State private var grams = "100"

    private static let gramPresets = [50, 100, 150, 200, 250]

    private var recent: [Food] {
        var names = Set<String>()
        let matching = history.reversed().flatMap(\.foods).filter {
            (search.isEmpty || $0.name.localizedStandardContains(search)) && names.insert($0.name).inserted
        }
        return Array(matching.prefix(6))
    }

    private var recentMeals: [Meal] {
        var names = Set<String>()
        return Array(history.reversed().filter { meal in
            meal.foods.count > 1 && (search.isEmpty || meal.summary.localizedStandardContains(search))
                && names.insert(meal.summary).inserted
        }.prefix(4))
    }

    var body: some View {
        NavigationStack {
            List {
                if !recentMeals.isEmpty {
                    Section("最近整餐 · 仅复制食物与份量") {
                        ForEach(recentMeals) { meal in
                            Button { choose(meal.foods); dismiss() } label: {
                                LabeledContent(meal.summary, value: "\(Int(meal.kcal.rounded())) 千卡")
                                    .lineLimit(2)
                            }
                        }
                    }
                }
                if !recent.isEmpty {
                    Section("最近添加 · 沿用上次份量") {
                        ForEach(recent) { food in
                            Button { choose([food]); dismiss() } label: {
                                LabeledContent(food.name, value: "\(food.portion) · \(food.kcal.compact) 千卡")
                            }
                        }
                    }
                }
                let matches = Ingredient.library.filter { search.isEmpty || $0.name.localizedStandardContains(search) }
                Section("常用食物 · 每 100 克可食部") {
                    if matches.isEmpty { Text("没有匹配项，可返回手动填写。").foregroundStyle(.secondary) }
                    ForEach(matches) { item in
                        Button { ingredient = item; grams = "100" } label: {
                            LabeledContent(item.name, value: "\(item.kcal.compact) 千卡")
                        }
                        .accessibilityIdentifier("ingredient.\(item.name)")
                    }
                }
                Section {
                    Text("数值按单一食物估算。调料和烹调油需单独计入，包装食品请优先看标签。")
                    SourceLinks.food
                }
                .font(.footnote)
            }
            .navigationTitle(addedCount > 0 ? "常用食物 · 已加 \(addedCount) 项" : "常用食物")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "搜索食物")
            .toolbar {
                SheetHeader(title: addedCount > 0 ? "完成" : "关闭")
            }
            .sensoryFeedback(.success, trigger: addedFeedback)
            .sheet(item: $ingredient, onDismiss: {
                if let selected {
                    choose([selected])
                    self.selected = nil
                    if keepBrowsing {
                        keepBrowsing = false
                        addedCount += 1
                        addedFeedback += 1
                    } else {
                        dismiss()
                    }
                }
            }) { item in
                NavigationStack {
                    Form {
                        Section("可食重量") {
                            HStack(spacing: 6) {
                                ForEach(Self.gramPresets, id: \.self) { preset in
                                    let active = Int(grams.trimmed) == preset
                                    Button {
                                        gramFeedback += 1
                                        grams = String(preset)
                                    } label: {
                                        Text("\(preset)g")
                                            .font(.caption.bold().monospacedDigit())
                                            .frame(maxWidth: .infinity, minHeight: 36)
                                            .foregroundStyle(active ? Palette.ink : .primary)
                                            .background(active ? Palette.sun : Palette.input, in: Capsule())
                                    }
                                    .buttonStyle(PoisePressStyle(scale: 0.94))
                                    .accessibilityLabel("\(preset) 克")
                                }
                            }
                            HStack {
                                TextField("克", text: $grams).keyboardType(.decimalPad)
                                    .accessibilityLabel("食物克数").accessibilityIdentifier("food.grams")
                                Text("克")
                            }
                            if let food = item.food(grams: grams.decimal ?? 0) {
                                LabeledContent("本次估算", value: "\(food.kcal.compact) 千卡")
                                    .monospacedDigit()
                                let details = [
                                    food.protein.map { "蛋白 \($0.compact)g" },
                                    food.carbs.map { "碳水 \($0.compact)g" },
                                    food.fat.map { "脂肪 \($0.compact)g" }
                                ].compactMap { $0 }.joined(separator: " · ")
                                if !details.isEmpty {
                                    Text(verbatim: details)
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                Button("加入这餐") {
                                    keepBrowsing = false
                                    selected = food
                                    ingredient = nil
                                }
                                .buttonStyle(SunnyButton()).accessibilityIdentifier("library.add")
                                Button("加入并继续选") {
                                    keepBrowsing = true
                                    selected = food
                                    ingredient = nil
                                }
                                .frame(maxWidth: .infinity, minHeight: 40)
                                .font(.subheadline.weight(.semibold))
                                .accessibilityIdentifier("library.add.more")
                            } else {
                                Text("请检查克数，支持 1 至 3000 克，单项不超过 10000 千卡。")
                            }
                        }
                    }
                    .navigationTitle(item.name).navigationBarTitleDisplayMode(.inline)
                    .toolbar { SheetHeader(title: "返回") }
                    .sensoryFeedback(.selection, trigger: gramFeedback)
                }
                .presentationDetents([.medium, .large])
            }
        }
    }
}
