import SwiftUI

struct MindTrendCard: View {
    let trend: FeelingTrend
    @Binding var feeling: Feeling
    @Binding var days: Int
    @State private var selection: Date?
    @EnvironmentObject private var health: HealthKitService

    var body: some View {
        let summary = trend.summary(feeling)
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("自评趋势").font(.headline)
                Spacer()
                Picker("时间范围", selection: $days) {
                    Text("7 天").tag(7)
                    Text("28 天").tag(28)
                }
                .pickerStyle(.segmented).frame(maxWidth: 146)
            }
            Picker("对照指标", selection: $feeling) {
                ForEach(Feeling.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            if let mean = summary.mean {
                Text("平均\(feeling.rawValue) \(mean.formatted(.number.precision(.fractionLength(1)))) / 5 · 已记 \(summary.count) 天")
                    .font(.subheadline.weight(.semibold))
                dayChart
            } else {
                Text("近 \(days) 天还没有自评。选好上面三项并保存，就能在这里查看每日变化。")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Text("分值从 1 到 5，越高表示\(feeling == .stress ? "压力越大" : feeling == .mood ? "心情越好" : "精力越充沛")。未记录的日期留空。")
                .font(.caption).foregroundStyle(.secondary)
            Divider()
            Text("训练日与其他日").font(.headline)
            comparison(
                ("有训练记录", trend.summary(feeling) { $0.trained }),
                ("无训练记录", trend.summary(feeling) { !$0.trained })
            )
            Divider()
            Text("前一晚的睡眠").font(.headline)
            if let mean = trend.matchedSleep.mean {
                Text("有自评和睡眠的 \(trend.matchedSleep.count) 天，平均睡了 \(mean.formatted(.number.precision(.fractionLength(1)))) 小时。")
                    .font(.subheadline)
                comparison(
                    ("达到个人均值", trend.summary(feeling) { $0.hours.map { $0 >= mean } == true }),
                    ("低于个人均值", trend.summary(feeling) { $0.hours.map { $0 < mean } == true })
                )
            } else {
                Text("还没有同一天的自评和睡眠记录。可在「今日状态」连接苹果健康，或检查睡眠记录与读取权限。")
                    .font(.subheadline).foregroundStyle(.secondary)
                if health.isAvailable && health.hasRequestedAccess {
                    Button(health.isRefreshing ? "正在刷新…" : "刷新苹果健康") {
                        Task { await health.connectOrRefresh() }
                    }
                    .disabled(health.isRefreshing)
                }
            }
            Text("以训练开始日归入已完成训练，睡眠归入醒来的日期。只比较同时记录到的情况，不能说明因果关系。")
                .font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var dayChart: some View {
        let selected = trend.days.first { $0.date == selection } ?? trend.days.last { $0.checkIn != nil }
        return VStack(spacing: 8) {
            GeometryReader { bounds in
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(trend.days) { row in
                        VStack(spacing: 4) {
                            let score = row.checkIn?.value(for: feeling)
                            ZStack(alignment: .bottom) {
                                Capsule().fill(AppTheme.elevatedSurface)
                                if let score {
                                    Capsule().fill(WellbeingStyle.violet.opacity(selected?.date == row.date ? 1 : 0.58))
                                        .frame(height: 80 * CGFloat(score) / 5)
                                }
                            }
                            .frame(maxWidth: days == 7 ? 18 : 6, maxHeight: 80)
                            Circle().fill(row.trained ? WellbeingStyle.teal : Color.clear).frame(width: 5, height: 5)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(LocalDay(row.date).label)
                        .accessibilityValue(detail(row))
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { location in
                    let index = Int(location.x * CGFloat(trend.days.count) / max(1, bounds.size.width))
                    if trend.days.indices.contains(index) { selection = trend.days[index].date }
                }
            }
            .frame(height: 89)
            HStack {
                if let first = trend.days.first { Text(LocalDay(first.date).shortLabel) }
                Spacer()
                if trend.days.contains(where: { $0.trained }) {
                    Text("●  有训练记录").foregroundStyle(WellbeingStyle.teal)
                } else {
                    Text("点图查看当天记录")
                }
                Spacer()
                Text("今天")
            }
            .foregroundStyle(.secondary).font(.caption2)
            if let selected {
                Text("\(LocalDay(selected.date).shortLabel) · \(detail(selected))")
                    .font(.caption).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func detail(_ day: FeelingTrend.Observation) -> String {
        let rating = day.checkIn.map { "\(feeling.rawValue) \($0.value(for: feeling)) 分" } ?? "未自评"
        let hours = day.hours.map { "睡眠 \(String(format: "%.1f", $0)) 小时" } ?? "未读到睡眠"
        return "\(rating) · \(hours) · \(day.trained ? "有训练" : "无训练记录")"
    }

    private func comparison(_ first: (String, FeelingTrend.Group), _ second: (String, FeelingTrend.Group)) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let a = first.1.mean, let b = second.1.mean, min(first.1.count, second.1.count) >= 2 {
                comparisonRow(first.0, count: first.1.count, mean: a)
                comparisonRow(second.0, count: second.1.count, mean: b)
            } else {
                Text("\(first.0) \(first.1.count) 天，\(second.0) \(second.1.count) 天。两组各有至少 2 天自评后展示\(feeling.rawValue)均值。")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private func comparisonRow(_ label: String, count: Int, mean: Double) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text("\(label) · \(count) 天")
                Spacer(minLength: 4)
                Text("\(feeling.rawValue) \(mean.formatted(.number.precision(.fractionLength(1)))) 分").bold()
            }
            .font(.subheadline)
            ProgressView(value: mean, total: 5).accessibilityHidden(true)
        }
    }
}
