import SwiftUI

struct BeijingHome: View {
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        Screen {
            header
            Button { router.panel = .directory() } label: {
                Label("想去哪儿？搜景点、街区、美食", systemImage: "magnifyingglass")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 17)
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                    .paperCard(28)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("guide.search")

            if let first = store.city.themes.first {
                Button { router.panel = .collection(first.id) } label: {
                    ZStack(alignment: .bottomLeading) {
                        Photo("bjHall").frame(height: 202)
                        LinearGradient(colors: [.clear, .black.opacity(0.08), .black.opacity(0.74)],
                                       startPoint: .top, endPoint: .bottom)
                        HStack(alignment: .bottom) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("第一次来北京").font(.title.bold())
                                Text("从 \(first.ids.count) 个经典去处开始选").font(.subheadline.weight(.medium))
                            }
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.headline.bold()).foregroundStyle(Color.ink)
                                .frame(width: 42, height: 42).background(Color.sun, in: Circle())
                        }
                        .foregroundStyle(.white).multilineTextAlignment(.leading).padding(20)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 29, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("guide.first")
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: type.isAccessibilitySize ? 2 : 4),
                      spacing: 14) {
                shortcut("景点大全", "square.grid.2x2.fill", .sun, .directory(), "list")
                shortcut("门票预约", "ticket.fill", Color(red: 1, green: 0.79, blue: 0.66), .tickets, "tickets")
                shortcut("一日玩法", "calendar", Color(red: 0.70, green: 0.88, blue: 0.82), .dayIdeas, "ideas")
                shortcut("出行贴士", "lightbulb.fill", Color(red: 0.79, green: 0.81, blue: 1), .tips, "tips")
            }
            .padding(.vertical, 3)

            if store.trip.count > 0 { nextDay }
            heading("按兴趣逛", .interests)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(store.city.themes.dropFirst()) { group in
                        Button { router.panel = .collection(group.id) } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                Photo(group.image).frame(width: 144, height: 106)
                                    .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                                Text(group.title).font(.headline)
                                Text("\(group.ids.count) 个去处").font(.caption).foregroundStyle(.secondary)
                            }
                            .frame(width: 144, alignment: .leading)
                            .contentShape(Rectangle())
                            .multilineTextAlignment(.leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            exploreTools
            heading("北京人气地标", .directory())
            ForEach(store.city.places.prefix(6)) { place in
                DestinationRow(place: place, root: true)
            }
            Button { router.show(.discover) } label: {
                Label("去走一条北京漫游路线", systemImage: "figure.walk")
            }
            .buttonStyle(SunButtonStyle())
            .accessibilityIdentifier("guide.walks")
            Button { router.panel = .visited } label: {
                Label("在北京，我去过 \(store.trip.visits.count) 个地方", systemImage: "checkmark.circle")
                    .frame(maxWidth: .infinity, minHeight: 48).paperCard()
            }
            .accessibilityIdentifier("guide.visited")
            Text("封面为北京主题示意图。地点资料可离线查看，余票与临时开放以官方通知为准。")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var exploreTools: some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            exploreButton("北京 16 区", subtitle: "分区看玩法", icon: "map.fill",
                          panel: .areas, id: "areas", tint: Color(red: 0.7, green: 0.88, blue: 0.82))
            let count = store.city.places.filter { $0.discovery != nil }.count
            exploreButton("现场找一找", subtitle: "\(count) 道观察题", icon: "binoculars.fill",
                          panel: .discoveries, id: "discoveries", tint: .sun)
        }
    }

    private func exploreButton(_ title: String, subtitle: String, icon: String, panel: Panel,
                               id: String, tint: Color) -> some View {
        Button { router.panel = panel } label: {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .frame(width: 34, height: 34).background(tint, in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.subheadline.bold())
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 11).padding(.vertical, 14)
            .paperCard(21).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("guide." + id)
    }

    private var header: some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            Button { router.panel = .cities } label: {
                HStack(spacing: 7) {
                    Text("北京").font(.largeTitle.bold())
                    Image(systemName: "chevron.down").font(.subheadline.bold())
                }
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            }
            .accessibilityLabel("选择城市，当前北京")
            .accessibilityIdentifier("city")
            Button { router.panel = .trip } label: {
                HStack(spacing: 6) {
                    Image(systemName: "calendar")
                    Text("我的行程")
                    if store.trip.count > 0 {
                        Text("\(store.trip.count)").font(.caption.bold())
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .foregroundStyle(Color.ink).background(Color.sun, in: Capsule())
                    }
                }
                .font(.subheadline.bold())
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .floatingPill()
            }
            .accessibilityIdentifier("guide.trip")
        }
        .buttonStyle(.plain)
    }

    private var nextDay: some View {
        Button { router.panel = .trip } label: {
            let day = store.trip.current
            let places = store.city.items(store.trip.currentIDs)
            HStack(spacing: 13) {
                Image(systemName: "calendar.badge.clock").font(.title2)
                VStack(alignment: .leading, spacing: 5) {
                    Text("我的行程 · 第 \(day) 天").font(.headline)
                    Text(places.isEmpty ? "今天还没安排，去看看其他日期" : places.map(\.name).joined(separator: " → "))
                        .font(.subheadline).lineLimit(2).foregroundStyle(.secondary)
                }
                Spacer(minLength: 1)
                Image(systemName: "chevron.right").font(.footnote.bold())
            }
            .multilineTextAlignment(.leading)
            .padding(17).paperCard(22)
        }
        .buttonStyle(.plain)
    }

    private func shortcut(_ title: String, _ icon: String, _ color: Color, _ panel: Panel, _ id: String) -> some View {
        Button { router.panel = panel } label: {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 21, weight: .medium))
                    .foregroundStyle(Color.ink).frame(width: 52, height: 52)
                    .background(color.gradient, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                Text(title).font(.subheadline.weight(.semibold)).minimumScaleFactor(0.87)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("guide." + id)
    }

    private func heading(_ title: String, _ panel: Panel) -> some View {
        Button { router.panel = panel } label: {
            HStack {
                Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                Text("全部").font(.subheadline)
                Image(systemName: "chevron.right").font(.caption.bold())
            }
            .frame(minHeight: 43)
        }
        .buttonStyle(.plain)
        .padding(.bottom, -8)
    }
}

struct PlaceArtwork: View {
    let place: Destination
    var size: CGFloat = 68

    private var symbol: (String, Color) {
        switch place.kind {
        case "名胜古迹": ("building.columns.fill", .orange)
        case "胡同街区": ("house.lodge.fill", .brown)
        case "长城山野": ("mountain.2.fill", .teal)
        case "公园花园": ("leaf.fill", .green)
        case "乐园亲子": ("balloon.2.fill", .pink)
        case "艺术演出": ("theatermasks.fill", .purple)
        case "城市地标": ("building.2.fill", .blue)
        case "京味美食": ("fork.knife", .red)
        default: ("books.vertical.fill", .indigo)
        }
    }

    var body: some View {
        Group {
            if let image = place.image {
                Photo(image)
            } else {
                ZStack {
                    symbol.1.opacity(0.13)
                    Image(systemName: symbol.0).font(.system(size: size * 0.4))
                        .foregroundStyle(symbol.1.gradient)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.25, style: .continuous))
        .accessibilityHidden(true)
    }
}

struct CityBookmark: View {
    let place: Destination
    var scope = "destination"
    @Environment(TravelStore.self) private var store

    var body: some View {
        let saved = store.trip.favorites.contains(place.id)
        Button {
            store.updateTrip { $0.toggleFavorite(place.id) }
        } label: {
            Image(systemName: saved ? "bookmark.fill" : "bookmark")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(saved ? Color.ink : Color.primary)
                .frame(width: 36, height: 36)
                .background(saved ? Color.sun : Color.canvas, in: Circle())
                .frame(width: 45, height: 46)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel((saved ? "取消收藏" : "收藏") + place.name)
        .accessibilityIdentifier(scope + ".save." + place.id)
        .accessibilityAddTraits(saved ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: saved)
    }
}

struct DestinationRow: View {
    let place: Destination
    var root = false
    var questionFirst = false
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        HStack(spacing: 0) {
            Group {
                if root {
                    Button { router.panel = .destination(place.id) } label: { content }
                } else {
                    NavigationLink(value: Panel.destination(place.id, questionFirst: questionFirst)) { content }
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier((root ? "root.place." : "guide.place.") + place.id)
            CityBookmark(place: place, scope: root ? "root" : "guide").padding(.trailing, 6)
        }
        .paperCard(22)
    }

    private var content: some View {
        HStack(alignment: .center, spacing: 12) {
            if !type.isAccessibilitySize { PlaceArtwork(place: place) }
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    Text(place.name).font(.headline)
                    if store.trip.visits[place.id] != nil {
                        Image(systemName: "checkmark.seal.fill").foregroundStyle(.green).accessibilityLabel("去过")
                    }
                }
                Text(([place.district, place.listing?.grade, "约 " + place.duration] as [String?]).compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
                if let notice = place.notice {
                    Label(notice.title, systemImage: "megaphone")
                        .font(.caption.bold()).fixedSize(horizontal: false, vertical: true)
                }
                if questionFirst, let question = place.discovery?.question {
                    Text(question).font(.subheadline.weight(.medium))
                } else {
                    Text(place.ticket.map { [$0.mode, $0.bookingWindow].compactMap { $0 }.joined(separator: " · ") }
                         ?? "\(place.kind) · \(place.mode)")
                        .font(.caption.weight(.medium)).foregroundStyle(place.ticket == nil ? Color.secondary : Color.primary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 12).padding(.vertical, 12)
        .multilineTextAlignment(.leading)
        .contentShape(Rectangle())
    }
}
