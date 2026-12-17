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
        scaleEstimate(item, by: 1)
    }

    static func estimateText(_ value: Double, by factor: Double) -> String {
        guard let amount = Decimal(string: String(value), locale: Locale(identifier: "en_US_POSIX")) else {
            return Formatters.weight(value * factor)
        }
        return NSDecimalNumber(decimal: amount * Decimal(factor)).stringValue
    }

    mutating func scaleEstimate(_ original: MealDraftItem, by factor: Double) {
        guard id == original.id, [0.5, 1, 1.5, 2].contains(factor) else { return }
        let base = original.portion.isEmpty ? "原估算量" : original.portion
        portion = factor == 1 ? original.portion : "\(base) × \(Formatters.weight(factor))"
        energy = Self.estimateText(original.kcal, by: factor)
        protein = original.proteinG.map { Self.estimateText($0, by: factor) } ?? ""
        carbs = original.carbsG.map { Self.estimateText($0, by: factor) } ?? ""
        fat = original.fatG.map { Self.estimateText($0, by: factor) } ?? ""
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

struct MealForm: Equatable {
    let source: MealDraft
    var rows: [EditableFood]
    var mealType: MealType
    var timestamp: Date

    init(source: MealDraft? = nil, targetDate: Date) {
        let initial = source ?? MealDraft(
            mealType: .lunch, items: [], notes: "", uncertainties: [], rawInput: ""
        )
        self.source = initial
        rows = initial.items.isEmpty ? [EditableFood()] : initial.items.map(EditableFood.init)
        mealType = initial.mealType
        timestamp = targetDate
    }

    var hasContent: Bool {
        !source.items.isEmpty || rows.contains {
            [$0.name, $0.portion, $0.energy, $0.protein, $0.carbs, $0.fat].contains { !$0.isEmpty }
        }
    }

    var edited: MealDraft? {
        let items = rows.compactMap(\.validated)
        guard !items.isEmpty, items.count == rows.count else { return nil }
        var result = source
        result.items = items
        result.mealType = mealType
        guard AIDraftParser.isValidNumber(result.totalKcal) else { return nil }
        return result
    }
}

struct MealDraftEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var healthKit: HealthKitService
    @Binding var form: MealForm
    @Binding var saving: Bool
    @State private var saved = false
    @State private var message: String?

    private var source: MealDraft { form.source }
    private var edited: MealDraft? { form.edited }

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
            DatePicker("用餐时间", selection: $form.timestamp, in: ...Date(), displayedComponents: [.date, .hourAndMinute])
                .font(.subheadline)
            Picker("餐次", selection: $form.mealType) {
                ForEach(MealType.allCases) { type in Text(type.displayName).tag(type) }
            }
            .pickerStyle(.segmented)
            DraftWarnings(warnings: source.uncertainties)
            if !source.notes.isEmpty { Text(verbatim: source.notes).font(.footnote) }
            if !source.items.isEmpty {
                Text("照片难以判断克重和用油。按原估算调份量会同步换算热量和营养素，直接改份量文字时需自行核对数值。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            ForEach($form.rows) { $row in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        TextField("食物名称", text: $row.name)
                            .accessibilityLabel("食物名称")
                        if form.rows.count > 1 {
                            Button(role: .destructive) {
                                let id = row.id
                                form.rows.removeAll { $0.id == id }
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
                    if let original = source.items.first(where: { $0.id == row.id }) {
                        Menu {
                            ForEach([0.5, 1, 1.5, 2], id: \.self) { factor in
                                let kcal = EditableFood.estimateText(original.kcal, by: factor)
                                Button("原估算 × \(Formatters.weight(factor)) · \(kcal) kcal") {
                                    row.scaleEstimate(original, by: factor)
                                }
                            }
                        } label: {
                            Label("按原估算调份量", systemImage: "scalemass")
                                .font(.footnote.weight(.medium))
                                .frame(minHeight: 38)
                        }
                        .accessibilityHint("重新计算这项食物的热量和已知营养素，覆盖手动修改的数值。")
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
                form.rows.append(EditableFood())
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

            if healthKit.isAvailable && healthKit.hasRequestedAccess {
                Text("先保存到本机。如果已允许写入苹果健康，再同步本餐总热量。")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .disabled(saving || saved)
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
            let entry = try RecordStore.saveMeal(edited, date: form.timestamp, in: modelContext)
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
