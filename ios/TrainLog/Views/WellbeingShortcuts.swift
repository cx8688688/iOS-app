import SwiftUI

enum WellbeingStyle {
    static let violet = Color(red: 0.44, green: 0.34, blue: 0.78)
    static let lavender = Color(red: 0.94, green: 0.93, blue: 1.0)
    static let teal = Color(red: 0.16, green: 0.62, blue: 0.46)
    static let freshGreen = Color(red: 0.18, green: 0.69, blue: 0.44)
    static let coralOrange = Color(red: 0.92, green: 0.45, blue: 0.34)
    static let mint = Color(red: 0.87, green: 0.97, blue: 0.93)

    static let pageGradient = LinearGradient(
        colors: [
            Color(red: 0.955, green: 0.960, blue: 0.968),
            Color(red: 0.945, green: 0.950, blue: 0.960)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    static let spectrumGradient = LinearGradient(
        colors: [
            Color(red: 0.26, green: 0.76, blue: 0.53),
            Color(red: 0.36, green: 0.74, blue: 0.87),
            Color(red: 0.62, green: 0.56, blue: 0.88),
            Color(red: 0.95, green: 0.60, blue: 0.44)
        ],
        startPoint: .leading,
        endPoint: .trailing
    )
}

struct WellbeingShortcuts: View {
    @EnvironmentObject private var store: WellbeingStore
    @Environment(\.recordDay) private var recordDay
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var profile: BodyProfile
    @State private var destination: Destination?

    private enum Destination: String, Identifiable {
        case mind, fitness
        var id: String { rawValue }
    }

    var body: some View {
        if store.loadFailed {
            VStack(alignment: .leading, spacing: 8) {
                Text("暂时无法打开心理状态和身体年龄记录").font(.headline)
                Text("原文件已保留。请解锁设备后重试。").font(.subheadline)
                Button("重试") { Task { await store.open() } }.disabled(store.busy)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard()
        } else {
            let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
            let today = LocalDay(recordDay)
            let checked = store.journal.checkIns.contains { $0.day == today }
            let entry = store.journal.lifestyleChecks.first { $0.day <= today }
            layout {
                tile(
                    .mind, title: "心理状态", icon: "face.smiling.fill",
                    action: checked ? "今日已记录" : "今天感觉如何？",
                    caption: checked ? "查看近期趋势" : "心情 · 压力 · 精力",
                    ink: WellbeingStyle.violet,
                    showSpectrum: false
                )
                tile(
                    .fitness, title: "身体年龄", icon: "figure.run",
                    action: entry?.label ?? "评估生活方式",
                    caption: entry.map {
                        let d = Double(abs($0.delta)) / 10.0
                        return $0.delta == 0 ? "与档案持平" : ($0.delta < 0 ? "年轻 \(String(format: "%.1f", d)) 岁" : "偏高 \(String(format: "%.1f", d)) 岁")
                    } ?? "睡眠 · 活动 · 心肺",
                    ink: WellbeingStyle.freshGreen,
                    showSpectrum: entry != nil
                )
            }
            .disabled(!store.ready)
            .sheet(item: $destination) { page in
                switch page {
                case .mind: MindSheet()
                case .fitness: FitnessAgeSheet(profile: $profile)
                }
            }
        }
    }

    private func tile(
        _ page: Destination, title: String, icon: String, action: String, caption: String,
        ink: Color, showSpectrum: Bool
    ) -> some View {
        Button {
            destination = page
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(ink)
                        .frame(width: 22, height: 22)
                        .background(ink.opacity(0.12))
                        .clipShape(Circle())
                    Text(title)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AppTheme.textTertiary)
                }

                Text(action)
                    .font(.system(size: 17, weight: .bold).monospacedDigit())
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .padding(.top, 4)

                Text(caption)
                    .font(.system(size: 11.5))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)

                if showSpectrum {
                    Capsule()
                        .fill(WellbeingStyle.spectrumGradient)
                        .frame(height: 4)
                        .padding(.top, 2)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 100, alignment: .leading)
            .glassCard(padding: 0)
            .contentShape(Rectangle())
        }
        .buttonStyle(LiquidPressButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("wellbeing.\(page.rawValue)")
    }
}
