import SwiftUI

struct PlanScreen: View {
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let trail = store.trail
        let progress = store.journey
        let visited = progress.visited(in: trail).count
        Screen {
            VStack(alignment: .leading, spacing: 12) {
                Text(trail.title).font(.title.bold())
                Text(trail.summary).font(.subheadline).lineSpacing(4)
                if let brief = trail.brief {
                    Label(brief, systemImage: trail.theme.symbol)
                        .font(.footnote).foregroundStyle(.secondary)
                }
                ProgressView(value: Double(visited), total: Double(trail.stops.count))
                    .tint(Color.sun)
                    .accessibilityLabel("漫游进度")
                HStack {
                    Text("已到 \(visited) / \(trail.stops.count) 站")
                        .accessibilityIdentifier("plan.progress")
                    Spacer()
                    Text(progress.isComplete(trail) ? "已走完" : "全线余 \(progress.minutesLeft(in: trail)) 分钟")
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
            }
            .padding(20)
            .paperCard()
            if let plan = progress.activeOuting(in: trail) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("本次还要去 · 约 \(plan.minutes(in: trail, excluding: progress)) 分钟").font(.headline)
                    Text(plan.stops(in: trail, excluding: progress).map(\.shortName).joined(separator: " → "))
                        .font(.subheadline)
                    Button("恢复完整路线") {
                        store.change { current, _ in current.useFullRoute(pace: current.pace) }
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("plan.full")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .paperCard()
            }
            HStack(spacing: 10) {
                if !progress.isComplete(trail) {
                    NavigationLink(value: Panel.schedule) {
                        Label("按时间排", systemImage: "clock")
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .foregroundStyle(Color.ink)
                            .background(Color.sun, in: Capsule())
                    }
                    .accessibilityIdentifier("plan.schedule")
                }
                NavigationLink(value: Panel.invitation) {
                    Label("约朋友", systemImage: "paperplane")
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .floatingPill()
                }
                .accessibilityIdentifier("plan.invite")
            }
            .font(.subheadline.weight(.semibold))
            VStack(alignment: .leading, spacing: 14) {
                Text("给这段路留多久？")
                    .font(.headline)
                let layout = size.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: 8))
                    : AnyLayout(HStackLayout(spacing: 8))
                layout {
                    ForEach(Pace.allCases, id: \.self) { pace in
                        let selected = progress.pace == pace
                        Button {
                            store.change { journey, _ in journey.useFullRoute(pace: pace) }
                        } label: {
                            VStack(spacing: 5) {
                                Text(pace.title).font(.caption)
                                Text("\(pace.minutes(in: trail)) 分钟")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .padding(.vertical, 12)
                            .frame(maxWidth: .infinity)
                            .foregroundStyle(selected ? Color.ink : .primary)
                            .background(selected ? Color.sun : Color.paper,
                                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("pace." + pace.rawValue)
                    }
                }
                Text("切换节奏会恢复整条路线，保留打卡。预计用时含步行和停留，不含排队，尚未实地计时。")
                    .font(.footnote)
                    .lineSpacing(3)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 3)
            HStack {
                Text("任选一站出发").font(.title3.bold())
                Spacer()
                NavigationLink(value: Panel.map(store.stop.id)) {
                    Label("地图", systemImage: "map")
                        .font(.subheadline.weight(.medium))
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("plan.map")
            }
            ForEach(trail.stops) { stop in
                PlanStop(stop: stop)
            }
            VStack(alignment: .leading, spacing: 10) {
                Label("出发前", systemImage: "info.circle")
                    .font(.headline)
                Text("步行线路为体验样例。请按现场开放、通行与拍照提示游览，餐饮自选。遇到拥堵时，直接点选下一站，已经记下的内容都会保留。")
                    .font(.subheadline)
                    .lineSpacing(4)
                    .foregroundStyle(.secondary)
                Link(destination: trail.source) {
                    Label("查看当地旅游资料", systemImage: "arrow.up.right.square")
                        .frame(minHeight: 44)
                        .font(.subheadline)
                }
            }
            .padding(20)
            .paperCard()
            Button(progress.isComplete(trail) ? "查看护照" : "继续漫游") {
                router.show(progress.isComplete(trail) ? .passport : .walk)
            }
            .buttonStyle(SunButtonStyle())
        }
        .navigationTitle(trail.city + "路线")
    }
}

private struct PlanStop: View {
    let stop: Stop
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var size
    @State private var expanded = false

    var body: some View {
        let route = store.trail
        let progress = store.journey
        let number = (route.stops.firstIndex { $0.id == stop.id } ?? 0) + 1
        let visited = progress.visits[stop.id] != nil
        VStack(alignment: .leading, spacing: 12) {
            Button {
                store.change { $0.select(stop.id, in: $1) }
                router.show(.walk)
            } label: {
                HStack(spacing: 13) {
                    if !size.isAccessibilitySize {
                        Photo(stop.site.image)
                            .frame(width: 61, height: 63)
                            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(number) · \(stop.site.name)").font(.headline)
                        Text("约 \(progress.pace.minutes(at: stop)) 分钟 · " +
                             (visited ? "已打卡" : (store.stop.id == stop.id ? "当前站" : "待探索")))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 2)
                    Image(systemName: visited ? "checkmark.circle.fill" : "arrow.up.right.circle")
                        .font(.title2)
                }
                .multilineTextAlignment(.leading)
                .frame(minHeight: 50)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("选择这一站并返回漫游")
            .accessibilityIdentifier("stop." + stop.id)
            Text(stop.arrival)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
            if progress.pace == .slow || route.theme == .photo {
                Label(stop.photoTip, systemImage: "camera")
                    .font(.subheadline)
                    .lineSpacing(3)
            }
            DisclosureGroup("人多或进不去时", isExpanded: $expanded) {
                Text(stop.backup)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .font(.subheadline)
                    .lineSpacing(4)
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
            }
            .font(.subheadline.weight(.medium))
            .frame(minHeight: 44)
            .accessibilityIdentifier("backup." + stop.id)
        }
        .padding(17)
        .paperCard()
    }
}
