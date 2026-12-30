import SwiftUI

enum WellbeingStyle {
    static let violet = Color(red: 0.44, green: 0.34, blue: 0.78)
    static let lavender = Color(red: 0.94, green: 0.93, blue: 1.0)
    static let teal = Color(red: 0.16, green: 0.62, blue: 0.46)
    static let freshGreen = Color(red: 0.24, green: 0.73, blue: 0.51)
    static let coralOrange = Color(red: 0.92, green: 0.45, blue: 0.34)
    static let mint = Color(red: 0.87, green: 0.97, blue: 0.93)

    static let pageGradient = LinearGradient(
        colors: [
            Color(red: 0.87, green: 0.96, blue: 0.92),
            Color(red: 0.95, green: 0.985, blue: 0.97),
            Color(red: 0.97, green: 0.985, blue: 0.98)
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
                    ink: WellbeingStyle.violet, background: WellbeingStyle.lavender
                )
                tile(
                    .fitness, title: "身体年龄", icon: "figure.run",
                    action: entry?.label ?? "评估生活方式",
                    caption: entry.map {
                        let d = Double(abs($0.delta)) / 10.0
                        return $0.delta == 0 ? "与档案持平" : ($0.delta < 0 ? "年轻 \(String(format: "%.1f", d)) 岁" : "偏高 \(String(format: "%.1f", d)) 岁")
                    } ?? "睡眠 · 活动 · 心肺",
                    ink: WellbeingStyle.freshGreen, background: Color.white,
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
        ink: Color, background: Color, showSpectrum: Bool = false
    ) -> some View {
        Button {
            destination = page
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: icon).font(.headline)
                    Text(title).font(.subheadline.bold())
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.caption2.bold())
                }
                .foregroundStyle(ink)
                Text(action).font(.title3.weight(.bold).monospacedDigit()).padding(.top, 3)
                    .foregroundStyle(AppTheme.textPrimary)
                Text(caption).font(.caption).foregroundStyle(AppTheme.textSecondary)
                if showSpectrum {
                    Capsule()
                        .fill(WellbeingStyle.spectrumGradient)
                        .frame(height: 5)
                        .padding(.top, 2)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 108, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(background)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(Color.white.opacity(0.9), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.048), radius: 14, x: 0, y: 6)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(LiquidPressButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("wellbeing.\(page.rawValue)")
    }
}
