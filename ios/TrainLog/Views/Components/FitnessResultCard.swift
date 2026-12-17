import SwiftUI

struct FitnessResultCard: View {
    let entry: FitnessCheck
    let previous: FitnessCheck?

    private var baseline: FitnessCheck? {
        previous?.sex == entry.sex ? previous : nil
    }

    var body: some View {
        if let estimate = entry.estimate {
            VStack(spacing: 14) {
                VStack(spacing: 10) {
                    Label("体能年龄估算 · \(entry.day.shortLabel)", systemImage: "figure.run")
                        .font(.subheadline.weight(.semibold))
                    Text(estimate.label)
                        .font(.system(size: 42, weight: .bold, design: .rounded).monospacedDigit())
                        .accessibilityIdentifier("fitness.result")
                    if estimate.boundary == nil {
                        Text(ageComparison(estimate.years)).font(.subheadline.bold())
                    } else {
                        Text("档案年龄 \(entry.age) 岁 · 结果超出参考表，显示边界")
                            .font(.subheadline)
                    }
                    ageScale(estimate)
                    Text("估算峰值摄氧量 \(String(format: "%.1f", estimate.peak)) mL/kg/min")
                        .font(.footnote.monospacedDigit())
                    Text("仅反映心肺体能，不代表生物年龄或健康风险。")
                        .font(.caption)
                }
                .foregroundStyle(WellbeingStyle.teal)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(18)
                .background(WellbeingStyle.mint, in: RoundedRectangle(cornerRadius: 24))
                factors
            }
        }
    }

    private func ageComparison(_ years: Int) -> String {
        let delta = years - entry.age
        guard delta != 0 else { return "和档案年龄 \(entry.age) 岁相同" }
        return "比档案年龄 \(entry.age) 岁\(delta < 0 ? "低" : "高") \(abs(delta)) 岁"
    }

    private func ageScale(_ estimate: FitnessAge) -> some View {
        VStack(spacing: 4) {
            GeometryReader { bounds in
                let usable = max(0, bounds.size.width - 16)
                let x = CGFloat(estimate.years - 25) / 50 * usable
                ZStack(alignment: .leading) {
                    Capsule().fill(WellbeingStyle.teal.opacity(0.14)).frame(height: 7)
                    Capsule().fill(WellbeingStyle.teal.opacity(0.68)).frame(width: x + 8, height: 7)
                    Circle().fill(WellbeingStyle.teal).frame(width: 16, height: 16)
                        .overlay(Circle().stroke(.white, lineWidth: 2)).offset(x: x)
                }
            }
            .frame(height: 16)
            HStack {
                Text("25 岁")
                Spacer()
                Text("50 岁")
                Spacer()
                Text("75 岁")
            }
            .font(.caption2)
        }
        .padding(.vertical, 4)
        .accessibilityHidden(true)
    }

    private var factors: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let prior = baseline, let estimate = prior.estimate {
                Text("和上次相比").font(.headline)
                Text("\(prior.day.label) · \(estimate.label) · 档案 \(prior.age) 岁")
                    .font(.subheadline).foregroundStyle(.secondary)
                Text("下方显示各项变化对估算年龄的影响方向，其他条件按不变计算。")
                    .font(.caption).foregroundStyle(.secondary)
                if prior.age != entry.age {
                    factor("档案年龄", value: "\(entry.age) 岁", current: Double(entry.age), before: Double(prior.age))
                }
            } else {
                Text("哪些指标会影响结果？").font(.headline)
                Text(previous == nil ? "再次评估后，这里会显示每项变化对结果的影响方向。" : "两次档案使用了不同的性别公式，暂不比较。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            factor("腰围", value: "\(String(format: "%.1f", entry.waist)) cm", current: entry.waist, before: baseline?.waist)
            factor("静息心率", value: "\(String(format: "%.1f", entry.pulse)) 次/分", current: entry.pulse, before: baseline?.pulse)
            Text(entry.pulseDays > 0 ? "苹果健康 · 近 7 日中 \(entry.pulseDays) 天的均值" : "手动填写")
                .font(.caption).foregroundStyle(.secondary)
            factor("运动指数", value: String(format: "%.1f", entry.activityIndex), current: entry.activityIndex,
                   before: baseline?.activityIndex, inverse: true)
            Text(entry.activityLabel).font(.caption).foregroundStyle(.secondary)
            Text("只描述模型中的变化方向。测量波动、取整或参考表边界都可能影响结果，不建议为降低数字而改变运动强度。")
                .font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func factor(
        _ label: String, value: String, current: Double, before: Double?, inverse: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Divider().padding(.bottom, 4)
            HStack {
                Text(label).font(.subheadline.weight(.medium))
                Spacer()
                Text(value).font(.subheadline.bold().monospacedDigit())
            }
            if let before {
                if current == before {
                    Text("与上次相同").font(.caption).foregroundStyle(.secondary)
                } else {
                    let raises = (current > before) != inverse
                    Label("上次 \(String(format: "%.1f", before)) · 使估算年龄\(raises ? "升高" : "降低")",
                          systemImage: raises ? "arrow.up.right" : "arrow.down.right")
                        .font(.caption).foregroundStyle(raises ? AppTheme.textSecondary : WellbeingStyle.teal)
                }
            } else {
                Text(inverse ? "指数增加时，估算年龄趋低" : "\(label)增加时，估算年龄趋高")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
