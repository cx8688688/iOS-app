import Charts
import SwiftUI

private enum Metric: String, CaseIterable {
    case weight = "体重"
    case intake = "摄入"
}

struct TrendsView: View {
    @EnvironmentObject private var model: LightDayModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var range = 30
    @State private var metric = Metric.weight
    @State private var selection: Date?
    @State private var showAll = false

    private var selectedDay: Day? {
        selection.map { Day($0) }
    }

    var body: some View {
        let stats = Trends(model.diary, through: model.today, count: range)
        Picker("时间范围", selection: $range) {
            ForEach([7, 30, 90], id: \.self) { days in Text("近 \(days) 天").tag(days) }
        }
        .pickerStyle(.segmented)
        .onChange(of: range) { _, _ in selection = nil; showAll = false }

        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(measurement(stats).0).font(.footnote).foregroundStyle(.secondary)
                    Text(verbatim: measurement(stats).1)
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: selectedDay)
                        .lineLimit(1).minimumScaleFactor(0.65)
                }
                Spacer()
                Picker("选择指标", selection: $metric) {
                    ForEach(Metric.allCases, id: \.self) { value in Text(value.rawValue).tag(value) }
                }
                .pickerStyle(.segmented).frame(maxWidth: 135)
                .onChange(of: metric) { _, _ in selection = nil }
            }
            if metric == .weight && !stats.weightDays.isEmpty {
                weightChart(stats)
            } else if metric == .intake && !stats.mealDays.isEmpty {
                intakeChart(stats)
            } else {
                VStack(spacing: 14) {
                    Image(systemName: metric == .weight ? "scalemass" : "fork.knife").font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text("这段时间还没有\(metric.rawValue)记录").font(.subheadline)
                    Button(metric == .weight ? "记体重" : "记一餐") {
                        if metric == .weight { model.editor = .weight(model.today) }
                        else { model.openMeal() }
                    }
                    .buttonStyle(SunnyButton())
                }
                .padding(.vertical)
            }
            if let selection {
                Button {
                    model.day = min(Day(selection), model.today)
                    if metric == .intake { model.tab = .journal }
                    else { model.editor = .weight(model.day) }
                } label: {
                    Label("查看\(Day(selection).label)的记录", systemImage: "arrow.up.right.circle")
                        .font(.subheadline.bold())
                }
            }
            if metric == .weight, selection == nil, let delta = stats.weeklyChange {
                VStack(alignment: .leading, spacing: 4) {
                    LabeledContent("近 7 天均重变化",
                                   value: delta == 0 ? "持平" : (delta > 0 ? "+" : "") + delta.oneDecimal + " kg")
                        .font(.subheadline.bold())
                    Text("近 7 天称重 \(stats.recentWeek.count) 天，与前 7 天的 \(stats.previousWeek.count) 次称重比较。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(12)
                .background(Palette.mint.opacity(0.11), in: RoundedRectangle(cornerRadius: 16))
            }
            if metric == .weight ? !stats.weightDays.isEmpty : !stats.mealDays.isEmpty {
                Text(metric == .weight
                     ? "点按或拖动查看每天的数值。圆点代表实际称重，连线只表示走势。"
                     : "仅统计有饮食记录的日期。一天只记了一餐，也会计入均值。")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .card()
        .sensoryFeedback(.selection, trigger: selectedDay)
        .sensoryFeedback(.selection, trigger: range)
        .sensoryFeedback(.selection, trigger: metric)
        summary(stats)
        history(stats)
    }

    private func measurement(_ stats: Trends) -> (String, String) {
        if let selection {
            let date = Day(selection)
            let selected = stats.days.first { $0.day == date }
            let value = metric == .weight ? selected?.kg.map { "\($0.oneDecimal) kg" } : selected?.kcal.map { "\($0) 千卡" }
            return (date.label, value ?? "未记录")
        }
        if metric == .weight {
            return ("最近称重", stats.weightDays.last?.kg.map { "\($0.oneDecimal) kg" } ?? "—")
        }
        return ("日均已记录摄入", stats.meanIntake.map { "\($0) 千卡" } ?? "—")
    }

    private func weightChart(_ stats: Trends) -> some View {
        let values = stats.weightDays.compactMap(\.kg)
        let low = values.min() ?? 0
        let high = values.max() ?? 0
        let padding = max(0.5, (high - low) * 0.18)
        return Chart {
            ForEach(stats.weightDays) { point in
                if let kg = point.kg {
                    AreaMark(x: .value("日期", point.day.date),
                             yStart: .value("基线", low - padding), yEnd: .value("公斤", kg))
                        .foregroundStyle(LinearGradient(colors: [Palette.mint.opacity(0.24), .clear],
                                                        startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("日期", point.day.date), y: .value("公斤", kg))
                        .foregroundStyle(Palette.mint)
                        .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                        .interpolationMethod(.monotone)
                    PointMark(x: .value("日期", point.day.date), y: .value("公斤", kg))
                        .foregroundStyle(Palette.mint)
                        .symbolSize(selection.map { Day($0) == point.day } == true ? 76 : (range == 90 ? 9 : 28))
                        .accessibilityLabel("\(point.day.label)体重").accessibilityValue("\(kg.oneDecimal) 公斤")
                }
            }
            if let selection {
                RuleMark(x: .value("选中", Day(selection).date))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3])).foregroundStyle(.secondary)
            }
        }
        .chartYScale(domain: (low - padding)...(high + padding))
        .chartXScale(domain: model.today.adding(1 - range).date...model.today.date)
        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: .dateTime.month(.defaultDigits).day()) } }
        .chartXSelection(value: $selection)
        .frame(height: 195)
    }

    private func intakeChart(_ stats: Trends) -> some View {
        Chart {
            ForEach(stats.mealDays) { point in
                if let kcal = point.kcal {
                    BarMark(x: .value("日期", point.day.date, unit: .day), y: .value("千卡", kcal))
                        .foregroundStyle(Palette.sun.gradient).cornerRadius(4)
                        .accessibilityLabel("\(point.day.label)摄入").accessibilityValue("\(kcal) 千卡")
                }
            }
            if let selection {
                RuleMark(x: .value("选中", Day(selection).date))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3])).foregroundStyle(.secondary)
            }
        }
        .chartXScale(domain: Day.calendar.startOfDay(for: model.today.adding(1 - range).date)...Day.calendar.startOfDay(for: model.today.adding(1).date).addingTimeInterval(-1))
        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: .dateTime.month(.defaultDigits).day()) } }
        .chartXSelection(value: $selection)
        .frame(height: 195)
    }

    private func summary(_ stats: Trends) -> some View {
        let change = stats.weightChange.map { ($0 > 0 ? "+" : "") + $0.oneDecimal + " kg" }
        return VStack(spacing: 12) {
            LabeledContent("首末称重变化", value: change ?? "需至少两天称重")
            Divider()
            LabeledContent("平均体重 · \(stats.weightDays.count) 天",
                           value: stats.meanWeight.map { $0.oneDecimal + " kg" } ?? "—")
            LabeledContent("日均已记录摄入 · \(stats.mealDays.count) 天",
                           value: stats.meanIntake.map { "\($0) 千卡" } ?? "—")
        }
        .font(.subheadline.weight(.medium)).card()
    }

    @ViewBuilder private func history(_ stats: Trends) -> some View {
        let recorded = stats.days.reversed().filter { model.diary.hasEntry($0.day) }
        if !recorded.isEmpty {
            VStack(spacing: 8) {
                SectionHeading(title: "逐日记录") {
                    if recorded.count > 7 {
                        Button(showAll ? "收起" : "全部 \(recorded.count) 天") { showAll.toggle() }
                    }
                }
                VStack(spacing: 0) {
                    ForEach(recorded.prefix(showAll ? recorded.count : 7)) { day in
                        if day.id != recorded.first?.id { Divider() }
                        Button {
                            model.day = day.day
                            model.tab = .today
                        } label: {
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(day.day.label)
                                    let mood = model.diary.mood(day.day)?.rawValue
                                    let body = model.diary.bodyCheck(day.day) == nil ? nil : "身体评估"
                                    if mood != nil || body != nil {
                                        Text([mood, body].compactMap { $0 }.joined(separator: " · "))
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                .padding(.vertical, 6)
                                Spacer()
                                Text(day.kg.map { "\($0.oneDecimal) kg" } ?? "—")
                                Text(day.kcal.map { "\($0) 千卡" } ?? "—")
                                    .frame(minWidth: 76, alignment: .trailing)
                                Image(systemName: "chevron.right").font(.caption)
                            }
                            .font(.subheadline.monospacedDigit()).frame(minHeight: 48)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("查看当日日记并补记")
                    }
                }
                .card()
            }
        }
    }
}
