import SwiftUI

extension MealType {
    var symbol: String {
        switch self {
        case .breakfast: return "sunrise.fill"
        case .lunch: return "sun.max.fill"
        case .dinner: return "moon.stars.fill"
        case .snack: return "cup.and.saucer.fill"
        }
    }
    var color: Color {
        switch self {
        case .breakfast: return .orange
        case .lunch: return Palette.coral
        case .dinner: return .indigo
        case .snack: return Palette.mint
        }
    }
}

struct JournalView: View {
    @EnvironmentObject private var model: LightDayModel
    var body: some View {
        let meals = model.diary.entries(model.day)
        let nutrients = Nutrients(meals)
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text("已摄入 · \(meals.count) 条记录").font(.subheadline).foregroundStyle(.secondary)
                    Text("\(String(nutrients.kcal)) 千卡")
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
                Spacer()
                Button { model.openMeal(ai: true) } label: {
                    Label("智能记餐", systemImage: "sparkles")
                        .font(.subheadline.weight(.bold)).padding(.horizontal, 14).frame(minHeight: 44)
                        .foregroundStyle(Palette.ink)
                        .background(LinearGradient(colors: [Color(red: 1, green: 0.87, blue: 0.28), Palette.sun],
                                                   startPoint: .top, endPoint: .bottom), in: Capsule())
                        .shadow(color: Palette.sun.opacity(0.24), radius: 8, y: 4)
                }
                .buttonStyle(PoisePressStyle(scale: 0.95))
            }
            Divider()
            MacroLine(nutrients: nutrients)
            if nutrients.partial {
                Text("部分营养素未填。≥ 表示已知合计，— 表示没有数据。")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .card()

        SectionHeading(title: "三餐与加餐") {
            Button { model.editor = .menu } label: {
                Label("每周餐单", systemImage: "calendar").frame(minHeight: 44)
            }
            .accessibilityIdentifier("menu.open")
        }
        MealList(meals: meals, compact: false)
        Button { model.openMeal() } label: { Label("记一餐", systemImage: "plus") }
            .buttonStyle(SunnyButton()).accessibilityIdentifier("journal.add")
    }
}

struct MealList: View {
    @EnvironmentObject private var model: LightDayModel
    let meals: [Meal]
    let compact: Bool
    @State private var savedMenuFeedback = 0

    var body: some View {
        VStack(spacing: 0) {
            ForEach(MealType.allCases) { type in
                let entries = meals.filter { $0.type == type }
                let menuEntry = model.day == model.today ? model.diary.menuEntry(type, weekday: model.day.weekday) : nil
                let previousMeal = model.diary.previousMeal(type, before: model.day)
                if type != .breakfast { Divider().padding(.leading, 54) }
                HStack(spacing: 4) {
                    Button {
                        if entries.isEmpty { model.openMeal(type: type) }
                        else if entries.count == 1, let meal = entries.first { model.editor = .meal(meal, ai: false) }
                        else if compact { model.tab = .journal }
                        else { model.openMeal(type: type) }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: type.symbol).font(.body.weight(.semibold)).foregroundStyle(type.color)
                                .frame(width: 41, height: 41).background(type.color.opacity(0.13), in: Circle())
                            VStack(alignment: .leading, spacing: 4) {
                                Text(type.title).font(.body.weight(.semibold))
                                Text(verbatim: caption(entries))
                                    .font(.footnote).foregroundStyle(.secondary)
                                    .lineLimit(1).truncationMode(.tail)
                            }
                            Spacer(minLength: 2)
                            if !entries.isEmpty {
                                Text("\(String(Nutrients(entries).kcal)) 千卡")
                                    .font(.subheadline.weight(.semibold).monospacedDigit()).lineLimit(1)
                                    .minimumScaleFactor(0.78).layoutPriority(1)
                            }
                        }
                        .frame(minHeight: 65).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("meal.\(type.rawValue)")
                    .contextMenu {
                        Button { model.openMeal(type: type, ai: true) } label: {
                            Label("智能记\(type.title)", systemImage: "sparkles")
                        }
                        Button { model.openMeal(type: type) } label: {
                            Label("手动记\(type.title)", systemImage: "plus")
                        }
                        if entries.isEmpty, let entry = menuEntry {
                            Button { model.editor = .meal(entry.draft(on: model.day), ai: false) } label: {
                                Label("按餐单记\(type.title)", systemImage: "calendar")
                            }
                        } else if entries.isEmpty, let prev = previousMeal {
                            Button { model.editor = .meal(prev.repeated(on: model.day), ai: false) } label: {
                                Label("同上次\(type.title)", systemImage: "clock.arrow.circlepath")
                            }
                        }
                    }
                    if !compact {
                        Button { model.openMeal(type: type, ai: true) } label: {
                            Image(systemName: "sparkles").font(.subheadline.weight(.semibold))
                                .foregroundStyle(Palette.ink)
                                .frame(width: 31, height: 31)
                                .background(Palette.sun.opacity(0.92), in: Circle())
                                .frame(width: 40, height: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(PoisePressStyle(scale: 0.92))
                        .accessibilityLabel("智能记录\(type.title)")
                        .accessibilityIdentifier("meal.ai.\(type.rawValue)")
                    }
                    Button { model.openMeal(type: type) } label: {
                        Image(systemName: "plus").font(.body.weight(.semibold))
                            .frame(width: 31, height: 31)
                            .background(Palette.input, in: Circle())
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .accessibilityLabel("添加\(type.title)").accessibilityIdentifier("meal.add.\(type.rawValue)")
                    .buttonStyle(.plain)
                }
                if entries.isEmpty, let entry = menuEntry {
                    Button {
                        model.editor = .meal(entry.draft(on: model.day), ai: false)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "calendar").foregroundStyle(Palette.mint)
                            Text(verbatim: entry.recipe.summary).lineLimit(1)
                            Spacer(minLength: 4)
                            Text("\(Int(entry.recipe.kcal.rounded())) 千卡")
                                .foregroundStyle(.secondary).monospacedDigit().fixedSize()
                            Text("按餐单记").fontWeight(.semibold).foregroundStyle(Palette.mint).fixedSize()
                        }
                        .font(.footnote)
                        .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 44)
                        .background(Palette.mint.opacity(0.11), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(PoisePressStyle(scale: 0.985)).padding(.bottom, 10)
                    .accessibilityIdentifier("menu.use.\(type.rawValue)")
                } else if entries.isEmpty, let previous = previousMeal {
                    Button {
                        model.editor = .meal(previous.repeated(on: model.day), ai: false)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "clock.arrow.circlepath").foregroundStyle(.secondary)
                            Text(verbatim: previous.summary).lineLimit(1)
                            Spacer(minLength: 4)
                            Text("\(Int(previous.kcal.rounded())) 千卡")
                                .foregroundStyle(.secondary).monospacedDigit().fixedSize()
                            Text("同上次").fontWeight(.semibold).fixedSize()
                            Image(systemName: "chevron.right").font(.caption2)
                        }
                        .font(.footnote)
                        .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 44)
                        .background(Palette.input, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(PoisePressStyle(scale: 0.985)).padding(.bottom, 10)
                    .accessibilityLabel("沿用上次\(type.title)，\(previous.summary)")
                    .accessibilityHint("只复制食物与份量，核对后保存")
                    .accessibilityIdentifier("meal.repeat.\(type.rawValue)")
                }
                if !compact {
                    ForEach(entries) { meal in
                        Button { model.editor = .meal(meal, ai: false) } label: {
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(verbatim: meal.summary).font(.subheadline.weight(.medium)).lineLimit(3)
                                    Text(verbatim: [meal.time, meal.note].filter { !$0.isEmpty }.joined(separator: " · "))
                                        .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                }
                                Spacer(minLength: 2)
                                Text("\(Int(meal.kcal.rounded())) 千卡").font(.footnote.monospacedDigit())
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                            }
                            .multilineTextAlignment(.leading)
                            .padding(12).frame(maxWidth: .infinity, minHeight: 48)
                            .background(Palette.input, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(PoisePressStyle(scale: 0.985)).padding(.bottom, 10)
                        .contextMenu {
                            Button {
                                model.editor = .meal(meal.repeated(on: model.today), ai: false)
                            } label: {
                                Label(meal.day == model.today ? "再记一份" : "复用到今天", systemImage: "doc.on.doc")
                            }
                            Button {
                                let weekday = meal.day.weekday
                                model.save(edit: { $0.scheduleMeal(meal.asMenuEntry(weekday: weekday)) }) {
                                    savedMenuFeedback += 1
                                }
                            } label: {
                                Label("设为每周\(Day.weekdayNames[meal.day.weekday])\(meal.type.title)餐单", systemImage: "calendar.badge.plus")
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 15).padding(.vertical, 5).card(0)
        .sensoryFeedback(.success, trigger: savedMenuFeedback)
    }

    private func caption(_ entries: [Meal]) -> String {
        if entries.isEmpty { return "还没记录" }
        if !compact { return "\(entries.count) 条记录" }
        return entries.map(\.summary).joined(separator: "、")
    }
}
