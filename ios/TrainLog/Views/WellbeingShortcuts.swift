import SwiftUI

enum WellbeingStyle {
    static let violet = Color(red: 0.37, green: 0.23, blue: 0.69)
    static let lavender = Color(red: 0.92, green: 0.90, blue: 1)
    static let teal = Color(red: 0, green: 0.36, blue: 0.32)
    static let mint = Color(red: 0.83, green: 0.96, blue: 0.91)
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
                    caption: entry.map { "\($0.day.shortLabel) · 参考年龄" } ?? "睡眠 · 活动 · 心肺",
                    ink: WellbeingStyle.teal, background: WellbeingStyle.mint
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
        ink: Color, background: Color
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
                Text(action).font(.headline).padding(.top, 5)
                    .foregroundStyle(AppTheme.textPrimary)
                Text(caption).font(.caption).foregroundStyle(ink)
            }
            .multilineTextAlignment(.leading)
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 102, alignment: .leading)
            .background(background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("wellbeing.\(page.rawValue)")
    }
}
