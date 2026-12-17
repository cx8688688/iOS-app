import SwiftUI

extension LifestyleMetric.Group {
    var ink: Color {
        switch self {
        case .rest: return WellbeingStyle.violet
        case .movement: return Color(red: 0.08, green: 0.35, blue: 0.70)
        case .cardio: return Color(red: 0.70, green: 0.24, blue: 0.12)
        case .body: return WellbeingStyle.teal
        }
    }
}

struct LifestyleResultCard: View {
    let entry: LifestyleCheck
    let previous: LifestyleCheck?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var difference: String {
        let delta = entry.delta
        guard delta != 0 else { return "与档案年龄相同" }
        let distance = String(format: "%.1f", Double(abs(delta)) / 10)
        return "比档案年龄\(delta < 0 ? "低" : "高") \(distance) 岁"
    }

    var body: some View {
        let effects = entry.effects
        VStack(spacing: 14) {
            HStack {
                Label("生活方式参考年龄", systemImage: "leaf.fill").font(.headline)
                Spacer()
                Text(entry.day.shortLabel).font(.subheadline)
            }
            ZStack {
                if !typeSize.isAccessibilitySize {
                    Circle()
                        .fill(.white.opacity(0.83))
                        .shadow(color: WellbeingStyle.teal.opacity(0.08), radius: 16, y: 8)
                    ForEach(Array(effects.enumerated()), id: \.element.id) { index, item in
                        let width = 1 / CGFloat(effects.count)
                        Circle()
                            .trim(from: CGFloat(index) * width + 0.009, to: CGFloat(index + 1) * width - 0.009)
                            .stroke(item.metric.group.ink.opacity(0.76), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .accessibilityHidden(true)
                    }
                }
                VStack(spacing: 4) {
                    Text("档案 \(entry.age) 岁")
                        .font(.subheadline)
                    Text(entry.label)
                        .font(.system(size: typeSize.isAccessibilitySize ? 41 : 42, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.textPrimary)
                        .accessibilityIdentifier("fitness.result")
                    Text(difference)
                        .font(.subheadline.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(WellbeingStyle.mint, in: Capsule())
                }
                .multilineTextAlignment(.center)
            }
            .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 230)
            .frame(height: typeSize.isAccessibilitySize ? nil : 230)
            .padding(.vertical, 6)
            HStack(spacing: 6) {
                Image(systemName: "chart.bar.xaxis")
                Text("计入 \(effects.count) 项 · \(Set(entry.metrics.map(\.group)).count) 类数据")
            }
            .font(.subheadline.weight(.semibold))
            if let previous, previous.age == entry.age && previous.sex == entry.sex &&
                entry.metrics == previous.metrics && previous.heightCm == entry.heightCm {
                let shift = entry.delta - previous.delta
                Text(shift == 0 ? "与上次评估相同" :
                        "比 \(previous.day.shortLabel) \(shift < 0 ? "低" : "高") \(String(format: "%.1f", Double(abs(shift)) / 10)) 岁")
                    .font(.footnote)
            } else if previous != nil {
                Text("本次档案或计入项目有变化，请逐项对照。").font(.footnote)
            }
            Text("Vigor 自定义换算，仅供记录习惯。不能测量生物年龄、衰老速度或健康风险。")
                .font(.caption).multilineTextAlignment(.center)
        }
        .foregroundStyle(WellbeingStyle.teal)
        .frame(maxWidth: .infinity)
        .padding(18)
        .background(
            LinearGradient(colors: [Color(red: 0.93, green: 0.99, blue: 0.97), WellbeingStyle.mint],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 26, style: .continuous)
        )
    }
}

struct LifestyleFactors: View {
    let entry: LifestyleCheck
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("影响因素").font(.headline)
            Text("档案年龄 + 下列各项 = 生活方式参考年龄。点开查看来源和换算。")
                .font(.footnote).foregroundStyle(AppTheme.textSecondary)
            ForEach(entry.effects) { item in
                Divider()
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 5) {
                        if let reading = entry.readings[item.metric] {
                            Text("来源 · \(reading.origin(on: entry.day))")
                        }
                        Text(item.rule)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(.top, 5)
                } label: {
                    row(item)
                }
                .accessibilityIdentifier("lifestyle.factor.\(item.metric.rawValue)")
            }
            let missing = LifestyleMetric.allCases.filter { $0 != .habit && entry.readings[$0] == nil }
            if !missing.isEmpty {
                Divider()
                Text("未计入 · " + missing.map(\.title).joined(separator: "、"))
                    .font(.footnote).foregroundStyle(AppTheme.textSecondary)
            }
            if !entry.usesHabit && entry.habit != nil {
                Text("已有训练时长，运动问卷只用于心肺体能对照。")
                    .font(.footnote).foregroundStyle(AppTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func row(_ item: LifestyleEffect) -> some View {
        let metric = item.metric
        let flow = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 8))
        return flow {
            HStack(spacing: 10) {
                Image(systemName: metric.icon)
                    .foregroundStyle(metric.group.ink)
                    .frame(width: 32, height: 32)
                    .background(metric.group.ink.opacity(0.09), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(metric.title).font(.subheadline.bold()).foregroundStyle(AppTheme.textPrimary)
                    if let reading = entry.readings[metric] {
                        Text("\(metric.format(reading.value)) \(metric.unit)")
                            .font(.footnote).foregroundStyle(AppTheme.textSecondary)
                    } else if let habit = entry.habit {
                        Text("\(habit.label) · \(metric.format(habit.index))")
                            .font(.caption).foregroundStyle(AppTheme.textSecondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(item.label)
                .monospacedDigit().font(.subheadline.bold())
                .foregroundStyle(item.tenths > 0 ? LifestyleMetric.Group.cardio.ink : WellbeingStyle.teal)
                .fixedSize(horizontal: true, vertical: false)
        }
        .frame(minHeight: 44)
    }
}

struct LifestyleTrend: View {
    let records: [LifestyleCheck]
    let end: Date
    @State private var selected: Date?

    var body: some View {
        let weeks = LifestyleWeek.recent(records, through: end)
        let values = weeks.compactMap(\.mean)
        let focus = weeks.first(where: { $0.start == selected }) ?? weeks.last(where: { $0.mean != nil })
        VStack(alignment: .leading, spacing: 12) {
            Text("身体年龄周趋势").font(.headline)
            if let week = focus, let mean = week.mean {
                Text("从 \(LocalDay(week.start).shortLabel) 起 · \(week.records.count) 次 · 周均 \(String(format: "%.1f", mean)) 岁")
                    .font(.subheadline.weight(.medium)).foregroundStyle(WellbeingStyle.teal)
            } else {
                Text("近 8 周没有已保存的评估。").font(.subheadline)
            }
            HStack(alignment: .bottom, spacing: 1) {
                ForEach(weeks) { week in
                    let active = week.start == focus?.start
                    Button {
                        selected = week.start
                    } label: {
                        VStack(spacing: 6) {
                            ZStack(alignment: .bottom) {
                                Capsule().fill(WellbeingStyle.teal.opacity(0.055)).frame(width: 12, height: 82)
                                if let mean = week.mean {
                                    let floor = (values.min() ?? mean) - 0.5
                                    let ceiling = (values.max() ?? mean) + 0.5
                                    Capsule()
                                        .fill(WellbeingStyle.teal.opacity(active ? 1 : 0.42))
                                        .frame(width: 12, height: max(8, 82 * (mean - floor) / (ceiling - floor)))
                                }
                            }
                            Text(week.start.formatted(.dateTime.month(.defaultDigits).day(.defaultDigits).locale(Locale(identifier: "en_US"))))
                                .font(.caption2.weight(active ? .bold : .regular))
                                .lineLimit(1).minimumScaleFactor(0.76)
                        }
                        .foregroundStyle(WellbeingStyle.teal)
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(week.mean == nil)
                    .accessibilityLabel("从\(LocalDay(week.start).shortLabel)起")
                    .accessibilityValue(week.mean.map { String(format: "%.1f 岁", $0) } ?? "无记录")
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            Text("按周一分组，点柱子看当周均值。高度按近 8 周的范围缩放，空周保留空白。计入的指标变化也会影响均值。")
                .font(.caption).foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }
}
