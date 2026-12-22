import SwiftUI

extension LifestyleMetric.Group {
    var ink: Color {
        switch self {
        case .rest: return WellbeingStyle.violet
        case .movement: return Color(red: 0.24, green: 0.52, blue: 0.92)
        case .cardio: return WellbeingStyle.coralOrange
        case .body: return WellbeingStyle.freshGreen
        }
    }
}

struct LifestyleResultCard: View {
    let entry: LifestyleCheck
    let previous: LifestyleCheck?
    var onEdit: (() -> Void)? = nil
    var onAskAI: (() -> Void)? = nil

    @Environment(\.dynamicTypeSize) private var typeSize

    private var deltaYears: Double {
        Double(entry.delta) / 10.0
    }

    private var statusBadgeText: String {
        if entry.delta <= -15 { return "状态年轻中" }
        if entry.delta < 0 { return "稳步向好" }
        if entry.delta == 0 { return "与档案持平" }
        return "建议关注恢复"
    }

    private var statusBadgeColor: Color {
        entry.delta <= 0 ? WellbeingStyle.freshGreen : WellbeingStyle.coralOrange
    }

    private var summarySentence: String {
        let distance = String(format: "%.1f", abs(deltaYears))
        if entry.delta < 0 {
            return "你的生活方式参考年龄比档案小 \(distance) 岁，已计入 \(entry.effects.count) 项习惯数据，请继续保持这样的好状态！"
        } else if entry.delta == 0 {
            return "你的生活方式参考年龄与档案年龄持平，已计入 \(entry.effects.count) 项习惯数据，可从下方影响因素寻找提升空间。"
        } else {
            return "你的生活方式参考年龄比档案高 \(distance) 岁，建议优先查看下方标橙的影响因素，逐步调整作息与运动。"
        }
    }

    private var pointerFraction: CGFloat {
        // Maps deltaYears in [-5.0, +5.0] to [0.05, 0.95] along the spectrum bar
        let clamped = max(-5.0, min(5.0, deltaYears))
        return CGFloat((clamped + 5.0) / 10.0)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                Text("身体年龄")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: entry.delta <= 0 ? "sparkles" : "exclamationmark.circle")
                        .font(.caption.weight(.semibold))
                    Text(statusBadgeText)
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(statusBadgeColor)
            }

            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(entry.label)
                    .font(.system(size: typeSize.isAccessibilitySize ? 40 : 44, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(statusBadgeColor)
                    .accessibilityIdentifier("fitness.result")

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("档案 \(entry.age) 岁")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                    Text(entry.delta == 0 ? "持平" : (entry.delta < 0 ? "年轻 \(String(format: "%.1f", abs(deltaYears))) 岁" : "偏高 \(String(format: "%.1f", abs(deltaYears))) 岁"))
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(AppTheme.textPrimary)
                }
            }

            // Signature green -> blue -> purple -> coral spectrum bar with triangle pointer
            VStack(spacing: 6) {
                GeometryReader { geo in
                    let xPos = max(8, min(geo.size.width - 8, geo.size.width * pointerFraction))
                    VStack(alignment: .leading, spacing: 4) {
                        Image(systemName: "arrowtriangle.down.fill")
                            .font(.system(size: 8))
                            .foregroundStyle(AppTheme.textPrimary)
                            .offset(x: xPos - 4)

                        Capsule()
                            .fill(WellbeingStyle.spectrumGradient)
                            .frame(height: 10)
                    }
                }
                .frame(height: 24)

                HStack {
                    Text("-5岁")
                    Spacer()
                    Text("0岁")
                    Spacer()
                    Text("+5岁")
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(AppTheme.textTertiary)
            }

            HStack(alignment: .top, spacing: 10) {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [Color(red: 0.78, green: 0.96, blue: 0.88), Color(red: 0.56, green: 0.86, blue: 0.74)],
                                center: .topLeading,
                                startRadius: 2,
                                endRadius: 16
                            )
                        )
                        .frame(width: 24, height: 24)
                    Image(systemName: entry.delta <= 0 ? "face.smiling" : "heart.text.square")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                }
                .padding(.top, 2)

                VStack(alignment: .leading, spacing: 6) {
                    Text(summarySentence)
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 6) {
                        Text("更新于 \(entry.day.label)")
                        if let previous, previous.age == entry.age && previous.sex == entry.sex &&
                            entry.metrics == previous.metrics && previous.heightCm == entry.heightCm {
                            let shift = entry.delta - previous.delta
                            Text("·")
                            Text(shift == 0 ? "与上次持平" : "较上次 \(shift < 0 ? "-" : "+")\(String(format: "%.1f", Double(abs(shift)) / 10)) 岁")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
                }
            }

            if onEdit != nil || onAskAI != nil {
                Divider().overlay(AppTheme.cardBorder)

                HStack(spacing: 0) {
                    if let onEdit {
                        Button(action: onEdit) {
                            Text(entry.day == LocalDay(Date()) ? "修改今日数据" : "评估今天数据")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(WellbeingStyle.freshGreen)
                                .frame(maxWidth: .infinity, minHeight: 36)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("fitness.edit")
                    }

                    if onEdit != nil && onAskAI != nil {
                        Divider().frame(height: 18).overlay(AppTheme.cardBorder)
                    }

                    if let onAskAI {
                        Button(action: onAskAI) {
                            Text("问问 AI")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(WellbeingStyle.freshGreen)
                                .frame(maxWidth: .infinity, minHeight: 36)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.045), radius: 16, x: 0, y: 6)
        )
    }
}

struct LifestyleFactors: View {
    let entry: LifestyleCheck
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("影响因素")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
                .padding(.bottom, 6)

            ForEach(entry.effects) { item in
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 5) {
                        if let reading = entry.readings[item.metric] {
                            Text("当前值：\(item.metric.format(reading.value)) \(item.metric.unit) · \(reading.origin(on: entry.day))")
                        } else if let habit = entry.habit {
                            Text("当前值：\(habit.label)")
                        }
                        Text(item.rule)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(.leading, 32)
                    .padding(.bottom, 8)
                } label: {
                    row(item)
                }
                .tint(AppTheme.textTertiary)
                .accessibilityIdentifier("lifestyle.factor.\(item.metric.rawValue)")
            }

            let missing = LifestyleMetric.allCases.filter { $0 != .habit && entry.readings[$0] == nil }
            if !missing.isEmpty {
                Divider().padding(.vertical, 6)
                Text("未填写 · " + missing.map(\.title).joined(separator: "、"))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.045), radius: 16, x: 0, y: 6)
        )
    }

    private func row(_ item: LifestyleEffect) -> some View {
        let metric = item.metric
        let flow = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 10))
        return flow {
            HStack(spacing: 12) {
                Image(systemName: metric.icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(metric.group.ink)
                    .frame(width: 24)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(metric.title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.textPrimary)
                    if let reading = entry.readings[metric] {
                        Text("\(metric.format(reading.value)) \(metric.unit)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(AppTheme.textTertiary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(item.label)
                .monospacedDigit()
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(item.tenths > 0 ? WellbeingStyle.coralOrange : WellbeingStyle.freshGreen)
                .fixedSize(horizontal: true, vertical: false)
        }
        .frame(minHeight: 46)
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
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("身体年龄周趋势")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                if let week = focus, let mean = week.mean {
                    Text("\(String(format: "%.1f", mean)) 岁")
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(WellbeingStyle.freshGreen)
                }
            }

            if let week = focus, let mean = week.mean {
                Text("自 \(LocalDay(week.start).shortLabel) 起 · \(week.records.count) 次评估 · 周均 \(String(format: "%.1f", mean)) 岁")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            } else {
                Text("近 8 周暂无已保存的评估。")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            HStack(alignment: .bottom, spacing: 6) {
                ForEach(weeks) { week in
                    let active = week.start == focus?.start
                    Button {
                        selected = week.start
                    } label: {
                        VStack(spacing: 6) {
                            ZStack(alignment: .bottom) {
                                Capsule()
                                    .fill(WellbeingStyle.freshGreen.opacity(0.08))
                                    .frame(width: 14, height: 84)
                                if let mean = week.mean {
                                    let floor = (values.min() ?? mean) - 0.5
                                    let ceiling = (values.max() ?? mean) + 0.5
                                    Capsule()
                                        .fill(WellbeingStyle.freshGreen.opacity(active ? 1.0 : 0.42))
                                        .frame(width: 14, height: max(10, 84 * (mean - floor) / (ceiling - floor)))
                                }
                            }
                            Text(week.start.formatted(.dateTime.month(.defaultDigits).day(.defaultDigits).locale(Locale(identifier: "en_US"))))
                                .font(.caption2.weight(active ? .bold : .regular).monospacedDigit())
                                .foregroundStyle(active ? WellbeingStyle.freshGreen : AppTheme.textTertiary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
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
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.045), radius: 16, x: 0, y: 6)
        )
    }
}
