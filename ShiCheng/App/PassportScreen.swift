import SwiftUI

struct PassportScreen: View {
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let trail = store.trail
        let journey = store.journey
        let visits = journey.visited(in: trail)
        let complete = journey.isComplete(trail)
        let routes = store.guide.routes(in: trail.cityID)
        Screen {
            PageTitle("城市护照") {
                Button { router.panel = .about } label: { RoundIcon(symbol: "info") }
                    .accessibilityLabel("关于拾城与隐私")
                    .accessibilityIdentifier("passport.about")
            }

            Button { router.panel = .plan } label: {
                VStack(spacing: 0) {
                    PhotoFan(photos: trail.fan)
                    HStack(spacing: 11) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.headline)
                            .foregroundStyle(Color.paper)
                            .frame(width: 42, height: 42)
                            .background(Color.primary, in: Circle())
                        Text(trail.title)
                            .font(.headline)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Text("\(visits.count) / \(trail.stops.count) 站")
                            .foregroundStyle(.secondary)
                            .font(.subheadline)
                            .monospacedDigit()
                        Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 10)
                    .padding(.leading, 12)
                    .padding(.trailing, 18)
                    .floatingPill()
                    .padding(.top, -44)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(trail.title)，已打卡 \(visits.count) 站，共 \(trail.stops.count) 站")
            .accessibilityIdentifier("passport.plan")

            HStack {
                Text("城市徽章")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button { router.panel = .album } label: {
                    HStack(spacing: 6) {
                        HStack(spacing: -7) {
                            ForEach(routes.prefix(3)) { route in
                                Image(route.badge)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 27, height: 27)
                                    .saturation(store.passport[route].isComplete(route) ? 1 : 0)
                            }
                        }
                        Text("\(store.passport.completed(in: routes)) / \(routes.count)").monospacedDigit()
                        Image(systemName: "chevron.right").font(.caption.bold())
                    }
                    .foregroundStyle(.secondary)
                    .font(.subheadline.weight(.medium))
                    .frame(minHeight: 44)
                }
                .accessibilityLabel("查看全部徽章，已点亮 \(store.passport.completed(in: routes)) 枚")
                .accessibilityIdentifier("passport.album")
            }
            .padding(.bottom, -9)

            Button { router.panel = .badge } label: {
                VStack(spacing: 0) {
                    BadgeArtwork(trail: trail, complete: complete)
                    HStack(spacing: 10) {
                        Text(trail.badgeTitle).font(.headline)
                        Spacer(minLength: 0)
                        Text(complete ? "\(trail.city) · 已点亮" : "还差 \(trail.stops.count - visits.count) 站")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                    }
                    .padding(18)
                }
                .paperCard(27)
                .clipShape(RoundedRectangle(cornerRadius: 27, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(trail.badgeTitle + (complete ? "，已点亮" : "，还差 \(trail.stops.count - visits.count) 站"))
            .accessibilityIdentifier("passport.badge")

            Button { router.panel = .journal } label: {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("漫游手记").font(.headline)
                        Text(visits.isEmpty ? "打卡后，写下你的发现" : "\(visits.count) 条沿途记录")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 1)
                    if !size.isAccessibilitySize {
                        HStack(spacing: -7) {
                            ForEach(visits.suffix(3)) { stop in
                                Photo(journey.taste(at: stop)?.image ?? stop.site.image)
                                    .frame(width: 37, height: 45)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 10).strokeBorder(Color.paper, lineWidth: 2)
                                    }
                            }
                        }
                    }
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                }
                .multilineTextAlignment(.leading)
                .padding(18)
                .paperCard(23)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("passport.journal")

            if complete {
                Button {
                    router.panel = .postcard
                } label: {
                    Label("制作城市纪念票", systemImage: "ticket")
                }
                .buttonStyle(SunButtonStyle())
                .accessibilityIdentifier("passport.postcard")
            } else {
                Button(visits.isEmpty ? "开始第一段漫游" : "继续探索") {
                    router.show(.walk)
                }
                .buttonStyle(SunButtonStyle())
            }
        }
    }
}

struct CityAlbum: View {
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router

    var body: some View {
        let routes = store.guide.routes(in: store.trail.cityID)
        let count = store.passport.completed(in: routes)
        Screen {
            VStack(alignment: .leading, spacing: 8) {
                Text(count == routes.count ? "集齐了，\(store.trail.city)" : "\(store.trail.city) · \(count) / \(routes.count)")
                    .font(.largeTitle.bold())
                Text("每走完一条路线，点亮一枚徽章。点击卡片翻到对应的护照页。")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .lineSpacing(4)
            }
            ForEach(routes) { route in
                let log = store.passport[route]
                let earned = log.isComplete(route)
                Button {
                    store.selectTrail(route.id)
                    router.show(.passport)
                } label: {
                    HStack(spacing: 14) {
                        Image(route.badge)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 93, height: 93)
                            .saturation(earned ? 1 : 0.12)
                            .opacity(earned ? 1 : 0.54)
                            .rotationEffect(.degrees(earned ? 6 : -7))
                            .shadow(color: .black.opacity(0.13), radius: 6, y: 4)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(route.badgeTitle).font(.title3.bold())
                            Text(route.title).font(.subheadline).foregroundStyle(.secondary)
                            Text(earned ? "已点亮 · 查看纪念票" : "\(log.visited(in: route).count) / \(route.stops.count) 站")
                                .font(.footnote.weight(.medium))
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.leading)
                    .padding(17)
                    .paperCard()
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("album." + route.theme.rawValue)
            }
        }
        .navigationTitle("徽章册")
    }
}

struct BadgeArtwork: View {
    let trail: Trail
    let complete: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let dark = scheme == .dark
            HStack(spacing: width * 0.026) {
                LinearGradient(
                    colors: dark
                        ? [Color(white: 0.68), .white, Color(white: 0.55), .white, Color(white: 0.66)]
                        : [Color(white: 0.73), Color(white: 0.32), Color(white: 0.77),
                           Color(white: 0.34), Color.ink],
                    startPoint: UnitPoint(x: 0.32, y: 0),
                    endPoint: UnitPoint(x: 0.64, y: 1)
                )
                .frame(width: width * 0.43, height: width * 0.41)
                .mask(alignment: .leading) {
                    VStack(alignment: .leading, spacing: -width * 0.05) {
                        ForEach(trail.wordmark.indices, id: \.self) { index in
                            Text(trail.wordmark[index])
                                .font(.system(size: width * 0.223, weight: .black).width(.compressed))
                                .tracking(-width * 0.002)
                                .lineLimit(1)
                                .minimumScaleFactor(0.35)
                                .frame(width: width * 0.43, height: width * 0.23, alignment: .leading)
                        }
                    }
                }
                .shadow(color: .black.opacity(0.15), radius: 8, y: 6)
                Image(trail.badge)
                    .resizable()
                    .scaledToFit()
                    .frame(width: width * 0.446)
                    .saturation(complete ? 1 : 0)
                    .opacity(complete ? 1 : 0.48)
                    .rotationEffect(.degrees(complete ? 4 : -9))
                    .shadow(color: .black.opacity(0.19), radius: 9, x: 1, y: 9)
            }
            .frame(width: width, height: proxy.size.height)
            .background(
                LinearGradient(colors: dark
                               ? [Color(white: 0.2), Color(white: 0.085), Color(white: 0.18)]
                               : [.white, Color(white: 0.935), .white],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            )
        }
        .aspectRatio(1.86, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

struct BadgeScreen: View {
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router

    var body: some View {
        let trail = store.trail
        let complete = store.journey.isComplete(trail)
        Screen {
            BadgeArtwork(trail: trail, complete: complete)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            Text(complete ? "这座城市，收入护照" : "把这枚徽章带回家")
                .font(.title2.bold())
            Text("在\(trail.title)的每一站手动打卡，即可点亮「\(trail.badgeTitle)」。选错、跳过线索或没有尝小吃都不影响记录。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineSpacing(4)
            VStack(spacing: 6) {
                ForEach(trail.stops) { stop in
                    let visit = store.journey.visits[stop.id]
                    Button {
                        store.change { $0.select(stop.id, in: $1) }
                        router.show(.walk)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: visit != nil ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                            Text(stop.site.name)
                            Spacer()
                            Text(visit == nil ? "去看看" : "已打卡").foregroundStyle(.secondary)
                                .font(.footnote)
                        }
                        .frame(minHeight: 51)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(18)
            .paperCard()
            if complete {
                NavigationLink(value: Panel.postcard) {
                    Label("制作城市纪念票", systemImage: "ticket")
                }
                .buttonStyle(SunButtonStyle())
            }
        }
        .navigationTitle(trail.badgeTitle)
    }
}

struct AboutScreen: View {
    @Environment(TravelStore.self) private var store

    var body: some View {
        Screen {
            VStack(alignment: .leading, spacing: 6) {
                Text("拾城").font(.largeTitle.bold())
                if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
                   let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
                    Text("版本 \(version) · 构建 \(build)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("about.version")
                }
            }
            Text("查城市指南，排一天行程，留一份自己的漫游记录。")
                .font(.headline)
            ForEach(topics, id: \.title) { topic in
                VStack(alignment: .leading, spacing: 9) {
                    Text(topic.title).font(.headline)
                    Text(topic.body)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineSpacing(4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(19)
                .paperCard()
            }
            Link(destination: store.trail.source) {
                Label("查看城市路线参考资料", systemImage: "arrow.up.right.square")
                    .font(.subheadline).frame(minHeight: 44)
            }
        }
        .navigationTitle("关于与隐私")
    }

    private var topics: [(title: String, body: String)] {
        [
            ("先看城市，再看屏幕", "在方便停留的位置使用手机。地点与漫游路线按现场开放和通行规则安排。时间为估计，预约、票价和余票请查官方平台。"),
            ("本机护照", "收藏、行程日期、核对标记、去过的地方、打卡时间和手记保存在这个应用的本机目录。无需账号，没有后台轨迹或自动打卡。手记里可以撤销单站打卡。"),
            ("地图与位置", "打开地图时使用系统地图服务搜索公开地点，步行预览会向系统地图查询两站间的路线。只有主动点显示位置才会申请定位，关闭权限仍可使用文字路线。"),
            ("分享由你决定", "文字行程含日期、地点和公开攻略。邀请卡含行程、路线图片和建议用时。纪念票含封面、徽章、站名，以及选过的镜头文字或小吃。两种图片都不附带手记、打卡时间和定位。你可以手动选择一张照片替换纪念票封面，拾城只在当次预览中处理，不保存或上传原图。分享前请检查画面。"),
            ("图片与资料", "城市图片和徽章为生成的概念素材，现场外观可能不同。文字根据公开资料整理，地点详情中可以查看出处。打开外部资料会访问对应网站。")
        ]
    }
}
