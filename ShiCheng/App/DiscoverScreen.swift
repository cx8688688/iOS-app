import SwiftUI

struct DiscoverScreen: View {
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let trail = store.trail
        let cover = CoverCard(trail: trail, journey: store.journey)
        Screen {
            PageTitle("发现") {
                HStack(spacing: 9) {
                    Button {
                        router.panel = .cities
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "mappin.and.ellipse")
                            Text(trail.city)
                            Image(systemName: "chevron.down").font(.caption2.bold())
                        }
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 13)
                        .frame(minHeight: 46)
                        .floatingPill()
                    }
                    .accessibilityLabel("选择城市，当前" + trail.city)
                    .accessibilityIdentifier("city")
                    Button {
                        router.panel = .search
                    } label: {
                        RoundIcon(symbol: "magnifyingglass")
                    }
                    .accessibilityLabel("搜索地点和美食")
                    .accessibilityIdentifier("search")
                }
                .buttonStyle(.plain)
            }

            RouteBar(routes: store.guide.routes(in: trail.cityID))
                .padding(.vertical, -4)
            Button {
                router.show(.walk)
            } label: {
                cover
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(trail.title)，\(cover.timeLabel)，\(cover.stopLabel)")
            .accessibilityHint("打开漫游")
            .accessibilityIdentifier("walk.start")

            let stacked = size >= .xxLarge
            let planLayout = stacked
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                : AnyLayout(HStackLayout(spacing: 8))
            planLayout {
                Button { router.panel = .plan } label: {
                    HStack(spacing: 11) {
                        Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                            .font(.headline)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("看看怎么走").font(.headline)
                            let stops = trail.stops.map(\.shortName)
                            ViewThatFits(in: .horizontal) {
                                Text(stops.joined(separator: " → ")).fixedSize()
                                Text(stops.joined(separator: "→")).fixedSize()
                                Text(stops.joined(separator: " → "))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(15)
                    .frame(minHeight: 72)
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("discover.plan")
                Button {
                    router.panel = store.journey.isComplete(trail) ? .invitation : .schedule
                } label: {
                    Label(store.journey.isComplete(trail) ? "约朋友" : "按时间排",
                          systemImage: store.journey.isComplete(trail) ? "paperplane" : "clock")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .frame(maxWidth: stacked ? .infinity : nil, minHeight: 44)
                        .foregroundStyle(Color.ink)
                        .background(Color.sun, in: Capsule())
                }
                .accessibilityIdentifier("discover.schedule")
                .padding(.leading, stacked ? 15 : 0)
                .padding(.trailing, stacked ? 15 : 13)
                .padding(.bottom, stacked ? 15 : 0)
            }
            .buttonStyle(.plain)
            .paperCard(23)
            .padding(.top, -3)

            HStack {
                Text("沿途发现")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button {
                    router.panel = .places
                } label: {
                    HStack(spacing: 5) {
                        Text("全部")
                        Image(systemName: "chevron.right").font(.caption.bold())
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 54, minHeight: 44)
                }
                .accessibilityIdentifier("places.all")
            }
            .padding(.bottom, -9)
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(trail.highlights) { place in
                    PlaceTile(spot: place)
                }
            }
            Button { router.panel = .invitation } label: {
                Label("做一张路线邀请卡", systemImage: "paperplane")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .floatingPill()
            .accessibilityIdentifier("discover.invite")
        }
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 13), count: size.isAccessibilitySize ? 1 : 2)
    }
}

struct RouteBar: View {
    let routes: [Trail]
    @Environment(TravelStore.self) private var store
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        if routes.count > 1 {
            let layout = size.isAccessibilitySize || routes.count > 3
                ? AnyLayout(VStackLayout(spacing: 4))
                : AnyLayout(HStackLayout(spacing: 3))
            layout {
                ForEach(routes) { trail in
                    let selected = trail.id == store.trail.id
                    Button {
                        store.selectTrail(trail.id)
                    } label: {
                        Label(trail.theme.title, systemImage: trail.theme.symbol)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(selected ? Color.primary : Color.secondary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(selected ? Color.paper : Color.clear, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(trail.theme.title + "，" + trail.title)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("theme." + trail.theme.rawValue)
                }
            }
            .padding(4)
            .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 26))
            .sensoryFeedback(.selection, trigger: store.trail.id)
        }
    }
}

struct CoverCard: View {
    let trail: Trail
    let journey: Journey
    @Environment(\.dynamicTypeSize) private var size

    var timeLabel: String {
        if let plan = journey.activeOuting(in: trail) {
            return "本次余 \(plan.minutes(in: trail, excluding: journey)) 分钟"
        }
        if !journey.visited(in: trail).isEmpty && !journey.isComplete(trail) {
            return "全线余 \(journey.minutesLeft(in: trail)) 分钟"
        }
        return "约 \(journey.pace.minutes(in: trail)) 分钟"
    }

    var stopLabel: String {
        if let plan = journey.activeOuting(in: trail) {
            return "\(plan.stops(in: trail, excluding: journey).count) 站"
        }
        if journey.isComplete(trail) { return "已走完" }
        let count = journey.visited(in: trail).count
        return count == 0 ? "\(trail.stops.count) 站" : "\(count)/\(trail.stops.count) 站"
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            CoverArtwork(trail: trail)
            VStack(alignment: .leading, spacing: 8) {
                Spacer(minLength: 90)
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(trail.title)
                            .font(.title.weight(.bold))
                            .fixedSize(horizontal: false, vertical: true)
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 10) {
                                Label(timeLabel, systemImage: "clock")
                                Text("｜").opacity(0.55)
                                Label(stopLabel, systemImage: "mappin.and.ellipse")
                            }
                            .fixedSize()
                            Text(timeLabel + " · " + stopLabel)
                        }
                        .font(.subheadline.weight(.medium))
                    }
                    .foregroundStyle(.white)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .shadow(color: .black.opacity(0.3), radius: 4, y: 1)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 23, weight: .bold))
                        .foregroundStyle(Color.ink)
                        .frame(width: 52, height: 52)
                        .background(Color.sun, in: Circle())
                        .overlay(Circle().strokeBorder(.white.opacity(0.28)))
                }
                .padding(20)
            }
            .background(
                LinearGradient(colors: [.clear, .black.opacity(0.07), .black.opacity(0.74)],
                               startPoint: .center, endPoint: .bottom)
            )
        }
        .background(Color.ink)
        .containerRelativeFrame(.vertical) { height, _ in
            max(size.isAccessibilitySize ? 283 : 214, min(height * 0.365, 336))
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: .black.opacity(0.09), radius: 10, y: 6)
    }
}

private struct CoverArtwork: View {
    let trail: Trail

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            ZStack(alignment: .top) {
                if trail.cover == "quanzhou" {
                    image(width: width)
                } else {
                    Photo(trail.cover)
                }
                Text(trail.wordmark.joined())
                    .font(.system(size: width * 0.28, weight: .black).width(.compressed))
                    .tracking(-width * 0.0015)
                    .lineLimit(1)
                    .minimumScaleFactor(0.25)
                    .foregroundStyle(.white.opacity(0.98))
                    .scaleEffect(x: 1, y: 1.13)
                    .frame(width: width * 0.89, height: width * 0.25)
                    .padding(.top, width * 0.032)
                if trail.cover == "quanzhou" {
                    image(width: width).mask { Spire() }
                }
            }
            .frame(width: width, height: height, alignment: .top)
            .clipped()
        }
        .accessibilityHidden(true)
    }

    private func image(width: CGFloat) -> some View {
        Image(trail.cover)
            .resizable()
            .frame(width: width, height: width * 1402 / 1122)
            .offset(y: -width * 0.094)
    }

    private struct Spire: Shape {
        func path(in rect: CGRect) -> Path {
            let scale = rect.width / 1122
            let points: [(CGFloat, CGFloat)] = [
                (779, 240), (784, 263), (790, 348), (790, 365), (794, 387), (831, 411),
                (834, 440), (722, 440), (724, 414), (767, 389), (772, 366), (768, 351), (775, 264)
            ]
            var path = Path()
            path.addLines(points.map { CGPoint(x: $0.0 * scale, y: $0.1 * scale - rect.width * 0.094) })
            path.closeSubpath()
            return path
        }
    }
}

struct PlaceTile: View {
    let spot: Spot
    @Environment(CityRouter.self) private var router

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Button {
                router.panel = .detail(spot.id)
            } label: {
                VStack(alignment: .leading, spacing: 0) {
                    Photo(spot.image)
                        .aspectRatio(1.15, contentMode: .fit)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 6) {
                            Text(spot.name).font(.headline).fixedSize()
                            Spacer(minLength: 0)
                            Text(spot.category.title).font(.caption).foregroundStyle(.secondary).fixedSize()
                        }
                        Text(spot.name).font(.headline)
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 14)
                }
                .paperCard(23)
                .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(spot.name + "，" + spot.category.title)
            .accessibilityIdentifier("place." + spot.id)
            Bookmark(spot: spot).padding(5)
        }
    }
}

struct CitySelector: View {
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router

    var body: some View {
        Screen {
            ForEach(store.guide.trails) { t in
                Button {
                    store.selectTrail(t.id)
                    router.show(.discover)
                } label: {
                    HStack(spacing: 14) {
                        Photo(t.cover)
                            .frame(width: 82, height: 95)
                            .clipShape(RoundedRectangle(cornerRadius: 17))
                        VStack(alignment: .leading, spacing: 6) {
                            Text(t.city).font(.title2.bold())
                            Text(t.title).font(.subheadline)
                            Text("\(t.theme.title) · 约 \(t.duration) 分钟")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if store.trail.id == t.id {
                            Image(systemName: "checkmark.circle.fill")
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(Color.ink, Color.sun)
                                .font(.title2)
                        }
                    }
                    .padding(14)
                    .paperCard()
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(store.trail.id == t.id ? .isSelected : [])
            }
            if store.guide.trails.count == 1 {
                Text("首站，\(store.trail.city)。这条短线可以完整体验，手动打卡无需定位。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 5)
            }
            NavigationLink(value: Panel.plan) {
                Label("查看这条路线", systemImage: "map")
            }
            .buttonStyle(SunButtonStyle())
        }
        .navigationTitle("城市与路线")
    }
}
