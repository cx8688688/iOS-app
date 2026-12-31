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
        CheckInTiles(day: day)
        CalorieCard(day: day, nutrients: Nutrients(meals), reference: ref, state: diary.planState(day))
        layout {
            WeightTile(day: day)
            WaterTile(day: day)
        }
        .fixedSize(horizontal: false, vertical: !textSize.isAccessibilitySize)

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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let day: Day
    let nutrients: Nutrients
    let reference: EnergyReference?
    let state: PlanState

    private var remaining: Int { (reference?.total ?? 0) - nutrients.kcal }
    private var title: String {
        if reference == nil { return "已记录热量" }
        return remaining >= 0 ? "剩余热量" : "超出参考"
    }

    private var nextMeal: MealType { model.diary.nextMealType(on: day) }

    private var reuseDraft: (title: String, icon: String, isMenu: Bool, meal: Meal)? {
        let entries = model.diary.entries(day).filter { $0.type == nextMeal }
        guard entries.isEmpty else { return nil }
        if day == model.today, let entry = model.diary.menuEntry(nextMeal, weekday: day.weekday) {
            return ("按餐单", "calendar", true, entry.draft(on: day))
        }
        if let prev = model.diary.previousMeal(nextMeal, before: day) {
            return ("同上次", "clock.arrow.circlepath", false, prev.repeated(on: day))
        }
        return nil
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
                            .monospacedDigit()
                            .tracking(-1.8).lineLimit(1).minimumScaleFactor(0.5)
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : .snappy(duration: 0.35), value: nutrients.kcal)
                            .accessibilityIdentifier("energy.amount")
                        Text("千卡").font(.caption.weight(.medium)).fixedSize()
                    }
                    .accessibilityElement(children: .combine)
                    if let reference {
                        Text("已摄入 \(String(nutrients.kcal)) / \(String(reference.total))")
                            .font(.footnote.weight(.medium)).lineLimit(2)
                        Meter(ratio: Double(nutrients.kcal) / Double(reference.total),
                              color: remaining >= 0 ? .primary : .orange, track: .primary.opacity(0.12))
                    } else if state == .inactive {
                        Text("仅统计已记录的饮食").font(.footnote).foregroundStyle(.secondary)
                    } else {
                        Text("热量缺口已暂停").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !type.isAccessibilitySize {
                    Color.clear.frame(maxWidth: .infinity).frame(height: 132)
                        .overlay {
                            GeometryReader { geo in
                                let size = min(220, max(0, geo.size.width * 1.17))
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
                .background(Palette.input.opacity(0.55), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.horizontal, -8)
            quickBar
                .padding(.horizontal, -8)
                .padding(.bottom, -8)
        }
        .card(20)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    @ViewBuilder private var quickBar: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            Button { model.openMeal(type: nextMeal, ai: true) } label: {
                Label("智能记\(nextMeal.title)", systemImage: "sparkles")
                    .font(.footnote.bold())
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(
                        LinearGradient(colors: [Color(red: 1, green: 0.87, blue: 0.28), Palette.sun],
                                       startPoint: .top, endPoint: .bottom),
                        in: Capsule()
                    )
            }
            .buttonStyle(PoisePressStyle(scale: 0.96))
            .accessibilityIdentifier("today.quick.ai")

            Button { model.openMeal(type: nextMeal) } label: {
                Label("记\(nextMeal.title)", systemImage: "plus")
                    .font(.footnote.bold())
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(Palette.input, in: Capsule())
            }
            .buttonStyle(PoisePressStyle(scale: 0.96))
            .accessibilityIdentifier("today.quick.meal")

            if let reuse = reuseDraft {
                Button { model.editor = .meal(reuse.meal, ai: false) } label: {
                    Label(reuse.title, systemImage: reuse.icon)
                        .font(.footnote.bold())
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(reuse.isMenu ? Palette.mint : .primary)
                        .padding(.horizontal, 12)
                        .frame(maxWidth: type.isAccessibilitySize ? .infinity : nil, minHeight: 40)
                        .background(
                            reuse.isMenu ? Palette.mint.opacity(0.13) : Palette.input,
                            in: Capsule()
                        )
                }
                .buttonStyle(PoisePressStyle(scale: 0.96))
                .accessibilityLabel("\(reuse.title)，\(nextMeal.title)")
                .accessibilityIdentifier("today.quick.reuse")
            }
        }
    }
}

struct HomePlan: View {
    @EnvironmentObject private var model: LightDayModel
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let progress = PlanProgress(model.diary, on: model.today)
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        Button {
            if progress == nil { model.editor = .plan }
            else { model.tab = .plan }
        } label: {
            Group {
                if let progress { summary(progress) }
                else { invitation }
            }
            .multilineTextAlignment(.leading)
            .foregroundStyle(Palette.ink)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                shape.fill(LinearGradient(colors: [Color(red: 1, green: 0.974, blue: 0.82),
                                                    Color(red: 1, green: 0.91, blue: 0.49), Palette.sun],
                                          startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            .overlay(shape.strokeBorder(.white.opacity(0.74)))
            .shadow(color: Palette.sun.opacity(0.18), radius: 14, y: 7)
            .contentShape(shape)
        }
        .buttonStyle(PoisePressStyle())
        .accessibilityLabel(accessibleSummary(progress))
        .accessibilityIdentifier(progress == nil ? "plan.start" : "plan.overview")
        .accessibilityHint(progress == nil ? "填写目标与复盘周期" : "查看当前计划详情和调整计划")
    }

    private func accessibleSummary(_ progress: PlanProgress?) -> String {
        guard let progress else { return "制定减重计划" }
        let status = progress.state == .active
            ? "第 \(progress.dayNumber) 天，\(progress.schedule.reviewDay.fullLabel)复盘"
            : progress.state.message
        let latest = progress.latest == nil ? "起点" : "最近称重"
        return "目标体重 \(progress.plan.goalKg.oneDecimal) 公斤，\(latest) \(progress.current.oneDecimal) 公斤，计划进度 \(progress.percent)%，\(status)"
    }

    private var invitation: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 9) {
                Text("从一个小目标开始").font(.headline)
                Text("也可先记心情、体重和饮食。").font(.footnote)
                HStack(spacing: 6) {
                    Image(systemName: "plus").font(.footnote.bold())
                    Text("制定减重计划").font(.subheadline.bold())
                }
                .foregroundStyle(.white).padding(.horizontal, 16)
                .frame(minHeight: 44).background(Palette.ink, in: Capsule())
            }
            Spacer(minLength: 0)
            if !type.isAccessibilitySize {
                Image(systemName: "flag.fill").font(.title).frame(width: 64, height: 64)
                    .background(.white.opacity(0.46), in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.8)))
                    .accessibilityHidden(true)
            }
        }
    }

    private func summary(_ progress: PlanProgress) -> some View {
        let review = progress.schedule.reviewDay
        let deadline = review.year == model.today.year ? review.label : "\(String(review.year))年\(review.label)"
        let caption = progress.state == .active ? "第 \(progress.dayNumber) 天 · \(deadline)复盘" : progress.state.message
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Label("目标体重", systemImage: "flag.fill").font(.subheadline.bold())
                    Image(systemName: "chevron.right").font(.caption2.bold())
                }
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(progress.plan.goalKg.oneDecimal)
                        .font(.system(size: 43, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .lineLimit(1).minimumScaleFactor(0.65)
                    Text("kg").font(.subheadline.bold())
                }
                Text("\(progress.latest == nil ? "起点" : "最近") \(progress.current.oneDecimal) kg")
                    .font(.subheadline.weight(.medium))
                Text(caption).font(.footnote).foregroundStyle(Palette.ink.opacity(0.78))
                if type.isAccessibilitySize {
                    Text("计划进度 \(progress.percent)%").font(.headline)
                    Meter(ratio: progress.fraction)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !type.isAccessibilitySize {
                ZStack {
                    Circle().fill(.white.opacity(0.32))
                    Circle().stroke(.white.opacity(0.62), lineWidth: 8)
                    Circle().trim(from: 0, to: CGFloat(progress.fraction))
                        .stroke(Palette.ink, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(reduceMotion ? nil : .smooth(duration: 0.55), value: progress.fraction)
                    VStack(spacing: 1) {
                        Text("\(progress.percent)%").font(.system(size: 23, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("计划进度").font(.system(size: 11, weight: .medium))
                    }
                }
                .frame(width: 90, height: 90).padding(6)
                .accessibilityElement(children: .ignore).accessibilityLabel("计划进度 \(progress.percent)%")
            }
        }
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
                .monospacedDigit()
                .contentTransition(.numericText())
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
                        .monospacedDigit()
                        .contentTransition(.numericText())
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
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .card(14)
        }
        .buttonStyle(PoisePressStyle()).accessibilityIdentifier("weight.open")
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("lightday.waterReference") private var target = 0
    @State private var quickCount = 0

    var body: some View {
        let water = model.diary.water(day)
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Button { model.editor = .water(day) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "drop.fill").foregroundStyle(Palette.sky)
                        Text("饮水").font(.subheadline.bold())
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer(minLength: 0)
                Button {
                    quickCount += 1
                    model.quickDrink(250, on: day)
                } label: {
                    Text("+250")
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(Palette.sky)
                        .padding(.horizontal, 8)
                        .frame(minHeight: 25)
                        .background(Palette.sky.opacity(0.14), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(PoisePressStyle(scale: 0.9))
                .disabled(model.isSaving)
                .accessibilityLabel("快速记录 250 毫升饮水")
                .accessibilityIdentifier("water.quick.250")
            }
            Button { model.editor = .water(day) } label: {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(verbatim: String(water))
                            .font(.system(.title, design: .rounded, weight: .bold))
                            .monospacedDigit()
                            .contentTransition(.numericText())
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
                                        .animation(reduceMotion ? nil : .snappy(duration: 0.35), value: water)
                                }
                        }
                    }
                    .frame(height: 27).frame(height: 32)
                    .accessibilityHidden(true)
                    Text(target > 0 ? "目标 \(String(target)) ml" : "每格 250 ml")
                        .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .contentShape(Rectangle())
            }
            .buttonStyle(PoisePressStyle())
            .accessibilityLabel("饮水，\(water) 毫升")
            .accessibilityIdentifier("water.open")
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .card(14)
        .sensoryFeedback(.impact(weight: .light), trigger: quickCount)
    }
}
