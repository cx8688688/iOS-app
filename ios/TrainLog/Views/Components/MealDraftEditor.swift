import SwiftData
import SwiftUI

struct EditableFood: Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var portion = ""
    var energy = ""
    var protein = ""
    var carbs = ""
    var fat = ""

    init() {}

    init(_ item: MealDraftItem) {
        id = item.id
        name = item.name
        portion = item.portion
        energy = Formatters.weight(item.kcal)
        protein = item.proteinG.map(Formatters.weight) ?? ""
        carbs = item.carbsG.map(Formatters.weight) ?? ""
        fat = item.fatG.map(Formatters.weight) ?? ""
    }

    private func number(_ raw: String) -> Double? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard text.allSatisfy({ $0.isNumber || $0 == "." }),
              let value = Double(text), AIDraftParser.isValidNumber(value) else { return nil }
        return value
    }

    var validated: MealDraftItem? {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, let kcal = number(energy) else { return nil }
        for value in [protein, carbs, fat] where !value.isEmpty && number(value) == nil { return nil }
        return MealDraftItem(
            id: id, name: title, portion: portion.trimmingCharacters(in: .whitespacesAndNewlines),
            kcal: kcal, proteinG: number(protein), carbsG: number(carbs), fatG: number(fat)
        )
    }
}

struct MealDraftEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var healthKit: HealthKitService
    let source: MealDraft

    @State private var rows: [EditableFood]
    @State private var mealType: MealType
    @State private var timestamp: Date
    @State private var saving = false
    @State private var saved = false
    @State private var message: String?

    init(source: MealDraft, targetDate: Date) {
        self.source = source
        _rows = State(initialValue: source.items.isEmpty ? [EditableFood()] : source.items.map(EditableFood.init))
        _mealType = State(initialValue: source.mealType)
        _timestamp = State(initialValue: targetDate)
    }

    private var edited: MealDraft? {
        let items = rows.compactMap(\.validated)
        guard !items.isEmpty, items.count == rows.count else { return nil }
        var result = source
        result.items = items
        result.mealType = mealType
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(source.items.isEmpty ? "记录这餐" : "核对估算结果").font(.headline)
                Spacer()
                if let edited {
                    Text("\(Int(edited.totalKcal.rounded())) kcal")
                        .font(.headline.monospacedDigit())
                }
            }
            DatePicker("用餐时间", selection: $timestamp, displayedComponents: [.date, .hourAndMinute])
                .font(.subheadline)
            Picker("餐次", selection: $mealType) {
                ForEach(MealType.allCases) { type in Text(type.displayName).tag(type) }
            }
            .pickerStyle(.segmented)
            DraftWarnings(warnings: source.uncertainties)
            if !source.notes.isEmpty { Text(verbatim: source.notes).font(.footnote) }
            if !source.items.isEmpty {
                Text("照片无法准确反映食材克重和用油。修改份量后，请一并核对热量和营养素。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            ForEach($rows) { $row in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        TextField("食物名称", text: $row.name)
                            .accessibilityLabel("食物名称")
                        if rows.count > 1 {
                            Button(role: .destructive) {
                                let id = row.id
                                rows.removeAll { $0.id == id }
                            } label: {
                                Image(systemName: "minus.circle").frame(width: 44, height: 44)
                            }
                            .accessibilityLabel("移除\(row.name)")
                        }
                    }
                    HStack {
                        TextField("份量（可选）", text: $row.portion)
                            .accessibilityLabel("份量")
                        TextField("热量", text: $row.energy)
                            .accessibilityLabel("热量，千卡")
                            .keyboardType(.decimalPad)
                            .frame(width: 85)
                        Text("kcal").font(.footnote)
                    }
                    DisclosureGroup("蛋白质、碳水、脂肪（克，可留空）") {
                        HStack {
                            nutrient("蛋白质", value: $row.protein)
                            nutrient("碳水", value: $row.carbs)
                            nutrient("脂肪", value: $row.fat)
                        }
                        .padding(.top, 6)
                    }
                    .font(.footnote)
                    if row.validated == nil && (!row.energy.isEmpty || !row.name.isEmpty) {
                        Text("请填写食物名称与热量，数值应为非负数。")
                            .font(.caption).foregroundStyle(AppTheme.failureRed)
                    }
                }
                .textFieldStyle(.roundedBorder)
                .padding(10)
                .background(AppTheme.elevatedSurface, in: RoundedRectangle(cornerRadius: 14))
            }

            Button {
                rows.append(EditableFood())
            } label: {
                Label("再加一种食物", systemImage: "plus.circle")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }

            Button { save() } label: {
                Text(saving ? "正在保存…" : "确认保存这餐")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(edited == nil ? AppTheme.elevatedSurface : AppTheme.sunshineYellow)
                    .foregroundStyle(AppTheme.textPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .accessibilityIdentifier("meal.save")
            .disabled(edited == nil)

            if healthKit.canWriteDietaryEnergy {
                Text("保存成功后，会将本餐总热量写入苹果健康。")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .disabled(saving || saved)
        .interactiveDismissDisabled(saving)
        .glassCard()
        .alert(saved ? "本机已保存" : "未能保存这餐", isPresented: Binding(
            get: { message != nil }, set: { if !$0 { message = nil } }
        )) {
            Button("好") { if saved { dismiss() } }
        } message: {
            Text(message ?? "")
        }
    }

    private func nutrient(_ name: String, value: Binding<String>) -> some View {
        VStack(alignment: .leading) {
            Text(name)
            TextField("克", text: value).keyboardType(.decimalPad)
                .accessibilityLabel("\(name)，克")
        }
    }

    private func save() {
        guard let edited, !saving, !saved else { return }
        saving = true
        do {
            let entry = try RecordStore.saveMeal(edited, date: timestamp, in: modelContext)
            saved = true
            let id = entry.id
            let kcal = entry.totalKcal
            let date = entry.loggedAt
            Task { @MainActor in
                do {
                    try await healthKit.saveDietaryEnergy(mealID: id, kcal: kcal, date: date)
                    dismiss()
                } catch {
                    message = "苹果健康写入失败，请检查权限。无需重复保存本餐。"
                }
                saving = false
            }
        } catch {
            saving = false
            message = "草稿仍在，可以重试。\(error.localizedDescription)"
        }
    }
}
