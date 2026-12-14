import SwiftUI
import Charts

struct TodayView: View {
    @EnvironmentObject private var model: LightDayModel
    @EnvironmentObject private var health: ActiveEnergy
    @Environment(\.dynamicTypeSize) private var textSize

    private var day: Day { model.day }
    private var diary: Diary { model.diary }

    var body: some View {
        let meals = diary.entries(day)
        let ref = diary.reference(day, activeKcal: health.value(on: day))
        let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 14)) : AnyLayout(HStackLayout(spacing: 14))
        CalorieCard(nutrients: Nutrients(meals), reference: ref, state: diary.planState(day))
        layout {
            WeightTile(day: day)
            WaterTile(day: day)
        }

        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(title: "三餐与加餐") {
                Button { model.tab = .journal } label: {
                    HStack(spacing: 4) { Text("全部"); Image(systemName: "chevron.right").font(.caption) }
                        .frame(minHeight: 40)
                }
                .foregroundStyle(.secondary)
            }
            MealList(meals: meals, compact: true)
        }

        if !diary.habits(day).isEmpty { HabitCard(day: day) }
    }
}

struct CalorieCard: View {
    @EnvironmentObject private var model: LightDayModel
    @Environment(\.dynamicTypeSize) private var type
    let nutrients: Nutrients
    let reference: EnergyReference?
    let state: PlanState

    private var remaining: Int { (reference?.total ?? 0) - nutrients.kcal }
    private var title: String {
        if reference == nil { return "已记录热量" }
        return remaining >= 0 ? "剩余热量" : "超出参考"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 0) {
                VStack(alignment: .leading, spacing: 9) {
                    Button { model.editor = .energy } label: {
                        HStack(spacing: 6) {
                            Text(title).font(.subheadline.bold())
                            Image(systemName: "info.circle").font(.footnote)
                        }
                        .frame(minHeight: 44)
                        .padding(.vertical, -6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("查看热量详情，\(title)")
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(verbatim: String(reference == nil ? nutrients.kcal : abs(remaining)))
                            .font(.system(size: 57, weight: .bold, design: .rounded))
                            .tracking(-1.8).lineLimit(1).minimumScaleFactor(0.5)
                            .contentTransition(.numericText())
                            .accessibilityIdentifier("energy.amount")
                        Text("千卡").font(.caption.weight(.medium)).fixedSize()
                    }
                    .accessibilityElement(children: .combine)
                    if let reference {
                        Text("已摄入 \(String(nutrients.kcal)) / \(String(reference.total))")
                            .font(.footnote.weight(.medium)).lineLimit(2)
                        Meter(ratio: Double(nutrients.kcal) / Double(reference.total),
                              color: remaining >= 0 ? Palette.ink : .orange)
                    } else if state == .inactive {
                        Button {
                            if model.day == model.today { model.editor = .plan } else { model.tab = .plan }
                        } label: {
                            Label("设置计划", systemImage: "flag.fill")
                                .font(.footnote.bold()).padding(.horizontal, 14).frame(minHeight: 44)
                                .foregroundStyle(.white).background(Palette.ink, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("plan.start")
                    } else {
                        Button { model.tab = .plan } label: {
                            Text(state.message).font(.subheadline.bold()).multilineTextAlignment(.leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !type.isAccessibilitySize {
                    Color.clear.frame(maxWidth: .infinity).frame(height: 132)
                        .overlay {
                            GeometryReader { geo in
                                let size = min(220, geo.size.width * 1.17)
                                Image("Bowl").resizable().scaledToFit()
                                    .frame(width: size, height: size)
                                    .rotationEffect(.degrees(-12))
                                    .shadow(color: Color(red: 0.38, green: 0.21, blue: 0.02).opacity(0.22), radius: 10, x: -2, y: 9)
                                    .position(x: geo.size.width * 0.65, y: geo.size.height * 0.47)
                            }
                        }
                        .accessibilityHidden(true)
                }
            }
            MacroLine(nutrients: nutrients)
                .padding(.vertical, 13)
                .background(.white.opacity(0.58), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.68)))
                .padding(.horizontal, -8)
                .padding(.bottom, -8)
        }
        .foregroundStyle(Palette.ink)
        .padding(20)
        .background {
            LinearGradient(colors: [Color(red: 1, green: 0.971, blue: 0.82),
                                    Color(red: 1, green: 0.92, blue: 0.55),
                                    Color(red: 1, green: 0.805, blue: 0.21)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(.white.opacity(0.69)))
        .shadow(color: Palette.sun.opacity(0.14), radius: 14, y: 6)
    }
}

struct MacroLine: View {
    let nutrients: Nutrients
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 14)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            metric("蛋白质", key: \.protein, color: Palette.coral)
            metric("碳水", key: \.carbs, color: Palette.mint)
            metric("脂肪", key: \.fat, color: Palette.sky)
        }
    }

    private func metric(_ title: String, key: KeyPath<Food, Double?>, color: Color) -> some View {
        let value = nutrients.amount(key)
        let partial = value != nil && nutrients.foods.contains { $0[keyPath: key] == nil }
        return VStack(spacing: 4) {
            HStack(spacing: 5) {
                Circle().fill(color).frame(width: 7, height: 7)
                Text(title).font(.caption.weight(.medium))
            }
            Text(verbatim: value.map { "\(partial ? "≥" : "")\($0.compact) g" } ?? "—")
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .lineLimit(1).minimumScaleFactor(0.65)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct WeightTile: View {
    let day: Day
    @EnvironmentObject private var model: LightDayModel

    var body: some View {
        let trends = Trends(model.diary, through: day, count: 7)
        let current = model.diary.latest(through: day)
        Button { model.editor = .weight(day) } label: {
            VStack(alignment: .leading, spacing: 7) {
                TileHeading(title: "体重", icon: "scalemass.fill", tint: Palette.mint)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(verbatim: current?.kg.oneDecimal ?? "—")
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text("kg").font(.footnote).foregroundStyle(.secondary)
                }
                if trends.weightDays.count >= 2, let low = trends.weightDays.compactMap(\.kg).min(),
                   let high = trends.weightDays.compactMap(\.kg).max() {
                    Chart(trends.weightDays) { point in
                        if let kg = point.kg {
                            AreaMark(x: .value("日期", point.day.date),
                                     yStart: .value("基线", low - 0.2), yEnd: .value("体重", kg))
                                .interpolationMethod(.monotone)
                                .foregroundStyle(LinearGradient(colors: [Palette.mint.opacity(0.30), .clear],
                                                                startPoint: .top, endPoint: .bottom))
                            LineMark(x: .value("日期", point.day.date), y: .value("体重", kg))
                                .interpolationMethod(.monotone)
                                .lineStyle(StrokeStyle(lineWidth: 2.8, lineCap: .round))
                                .foregroundStyle(Palette.mint)
                            if point.day == current?.day {
                                PointMark(x: .value("日期", point.day.date), y: .value("体重", kg))
                                    .foregroundStyle(Palette.mint).symbolSize(32)
                            }
                        }
                    }
                    .chartYScale(domain: (low - 0.2)...(high + 0.2))
                    .chartXScale(domain: day.adding(-6).date...day.date)
                    .chartXAxis(.hidden).chartYAxis(.hidden).frame(height: 32)
                    .accessibilityHidden(true)
                } else {
                    Text(current == nil ? "记下第一次称重" : "再记一天看变化")
                        .font(.caption).foregroundStyle(.secondary).frame(minHeight: 32)
                }
                Text(detail(current, change: trends.weightChange)).font(.caption.weight(.medium))
                    .foregroundStyle(.secondary).lineLimit(2).minimumScaleFactor(0.8)
            }
            .card(14)
        }
        .buttonStyle(.plain).accessibilityIdentifier("weight.open")
    }

    private func detail(_ current: WeighIn?, change: Double?) -> String {
        guard let current else { return "轻点记录" }
        if current.day != day { return "最近 · \(current.day.label)" }
        guard let change else { return "已记录" }
        return "近 7 天  \(change > 0 ? "+" : "")\(change.oneDecimal) kg"
    }
}

private struct TileHeading: View {
    let title: String
    let icon: String
    let tint: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon).foregroundStyle(tint)
            Text(title).font(.subheadline.bold())
            Spacer(minLength: 0)
            Image(systemName: "plus").font(.footnote.bold())
                .frame(width: 25, height: 25).background(tint.opacity(0.14), in: Circle())
        }
    }
}

private struct WaterTile: View {
    let day: Day
    @EnvironmentObject private var model: LightDayModel
    @AppStorage("lightday.waterReference") private var target = 0

    var body: some View {
        let water = model.diary.water(day)
        Button { model.editor = .water(day) } label: {
            VStack(alignment: .leading, spacing: 7) {
                TileHeading(title: "饮水", icon: "drop.fill", tint: Palette.sky)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(verbatim: String(water))
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text("ml").font(.footnote).foregroundStyle(.secondary)
                }
                HStack(spacing: 4) {
                    let filled = target > 0 ? min(8, Double(water) * 8 / Double(target)) : min(8, Double(water) / 250)
                    ForEach(0..<8, id: \.self) { i in
                        Capsule().fill(Palette.sky.opacity(0.12))
                            .overlay(alignment: .bottom) {
                                Capsule().fill(Palette.sky.gradient)
                                    .frame(height: 27 * min(1, max(0, CGFloat(filled) - CGFloat(i))))
                            }
                    }
                }
                .frame(height: 27).frame(height: 32)
                .accessibilityHidden(true)
                Text(target > 0 ? "目标 \(String(target)) ml" : "每格 250 ml")
                    .font(.caption.weight(.medium)).foregroundStyle(.secondary)
            }
            .card(14)
        }
        .buttonStyle(.plain).accessibilityIdentifier("water.open")
    }
}
