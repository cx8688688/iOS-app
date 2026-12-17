import SwiftUI

@main
struct ShiChengApp: App {
    @State private var store: TravelStore?
    @State private var loadFailure: String?
    @State private var canBrowse = false

    var body: some Scene {
        WindowGroup {
            Group {
                if let store {
                    CityShell()
                        .environment(store)
                } else if let loadFailure {
                    ContentUnavailableView {
                        Label("暂时无法打开拾城", systemImage: "book.closed")
                    } description: {
                        Text(loadFailure)
                    } actions: {
                        Button("重新读取") { load() }
                        if canBrowse {
                            Button("临时浏览，不保存") { load(temporary: true) }
                        }
                    }
                } else {
                    ProgressView("翻开城市手册")
                        .task { load() }
                }
            }
            .tint(Color.primary)
        }
    }

    private func load(temporary: Bool = false) {
        do {
            let guide = try Guidebook.bundled()
            let city = try CityGuide.bundled(trails: guide)
            canBrowse = true
            let url = temporary ? nil : try dataURL()
            store = try TravelStore(guide: guide, url: url, city: city)
        } catch PassportFile.Issue.newerVersion {
            loadFailure = "护照由较新版本保存。请更新拾城后再试，原文件会保留。"
        } catch {
            loadFailure = canBrowse
                ? "没能读取本机护照。原文件会保留，请检查设备存储或稍后重试。"
                : "没有读到完整的城市资料。请检查应用版本后重试。"
        }
    }

    private func dataURL() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        #if DEBUG
        if let run = ProcessInfo.processInfo.environment["SHICHENG_TEST_RUN"], let id = UUID(uuidString: run) {
            return base.appendingPathComponent("UITests").appendingPathComponent(id.uuidString + ".json")
        }
        #endif
        return base.appendingPathComponent("ShiCheng").appendingPathComponent("Passport.json")
    }
}

enum CityTab: String, CaseIterable {
    case guide, discover, walk, saved, passport

    var title: String {
        switch self {
        case .guide: "北京"
        case .discover: "发现"
        case .walk: "漫游"
        case .saved: "收藏"
        case .passport: "护照"
        }
    }

    var symbol: String {
        switch self {
        case .guide: "book.closed"
        case .discover: "location.north.circle"
        case .walk: "map"
        case .saved: "bookmark"
        case .passport: "person.text.rectangle"
        }
    }
}

enum Panel: Hashable, Identifiable {
    case cities, search, places, plan, journal, badge, postcard, about, invitation, schedule, album
    case directory(String? = nil, detailed: Bool = false), tickets, tips, trip, dayIdeas, interests, visited
    case destination(String, questionFirst: Bool = false, visit: Date? = nil), collection(String), dayIdea(String)
    case areas, area(String), discoveries
    case detail(String, route: String? = nil)
    case map(String, route: String? = nil)

    var id: Self { self }
}

@Observable
final class CityRouter {
    var tab: CityTab = .guide
    var panel: Panel?

    func selection(in city: String) -> CityTab {
        tab == .guide && city != "beijing" ? .discover : tab
    }

    func show(_ tab: CityTab) {
        self.tab = tab
        panel = nil
    }
}

struct CityShell: View {
    @Environment(TravelStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var navigation = CityRouter()

    var body: some View {
        @Bindable var route = navigation
        Group {
            switch navigation.selection(in: store.trail.cityID) {
            case .guide: BeijingHome()
            case .discover: DiscoverScreen()
            case .walk: WalkScreen()
            case .saved: SavedScreen()
            case .passport: PassportScreen()
            }
        }
        .id(store.trail.id)
        .safeAreaInset(edge: .top, spacing: 0) { StorageNotice() }
        .safeAreaInset(edge: .bottom, spacing: 0) { TabCapsule() }
        .background(Color.canvas.ignoresSafeArea())
        .sheet(item: $route.panel) { panel in
            NavigationStack {
                PanelView(panel: panel)
                    .navigationDestination(for: Panel.self) { panel in
                        PanelView(panel: panel)
                    }
            }
            .safeAreaInset(edge: .top, spacing: 0) { StorageNotice() }
            .presentationDragIndicator(.visible)
        }
        .environment(navigation)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active && store.storage == .unsaved { store.save() }
        }
    }
}

struct PanelView: View {
    let panel: Panel
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var navigation

    var body: some View {
        Group {
            switch panel {
            case .cities: CitySelector()
            case .directory(let kind, let detailed): CityDirectory(kind: kind, detailed: detailed)
            case .areas: DistrictIndex()
            case .area(let name): CityDirectory(district: name)
            case .discoveries: CityDirectory(discoveries: true)
            case .destination(let id, let questionFirst, let visit):
                if let place = store.city.place(id) { DestinationView(place: place, questionFirst: questionFirst, visit: visit) }
                else { ContentUnavailableView("地点已更新", systemImage: "map") }
            case .tickets: TicketGuide()
            case .tips: VisitorTips()
            case .trip: CityTripView()
            case .dayIdeas: SelectionIndex(plans: true)
            case .interests: SelectionIndex(plans: false)
            case .visited: VisitedPlaces()
            case .collection(let id): SelectionDetail(id: id, plan: false)
            case .dayIdea(let id): SelectionDetail(id: id, plan: true)
            case .search: PlaceDirectory(searching: true)
            case .places: PlaceDirectory(searching: false)
            case .plan: PlanScreen()
            case .map(let id, let route):
                if let trail = store.guide.resolve(route, relativeTo: store.trail), trail.stop(id) != nil {
                    WalkMap(initialID: id, trail: trail)
                } else {
                    ContentUnavailableView("地点已更新", systemImage: "map")
                }
            case .journal: JournalScreen()
            case .badge: BadgeScreen()
            case .postcard: PostcardScreen()
            case .invitation: InvitationScreen()
            case .schedule: OutingScreen()
            case .album: CityAlbum()
            case .about: AboutScreen()
            case .detail(let id, let route):
                if let trail = store.guide.resolve(route, relativeTo: store.trail),
                   let spot = trail.spots.first(where: { $0.id == id }),
                   let stop = trail.stop(for: spot) {
                    DetailScreen(spot: spot, stop: stop, trail: trail)
                } else {
                    ContentUnavailableView("地点已更新", systemImage: "map")
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("完成") { navigation.panel = nil }
                    .accessibilityIdentifier("panel.done")
            }
        }
    }
}

private struct StorageNotice: View {
    @Environment(TravelStore.self) private var store

    var body: some View {
        if store.storage != .ready {
            HStack {
                Image(systemName: "exclamationmark.circle")
                Text(message)
                    .font(.footnote.weight(.medium))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if store.storage != .temporary {
                    Button("重试") { store.save() }
                        .font(.subheadline.bold())
                        .frame(minHeight: 44)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 6)
            .foregroundStyle(.black)
            .background(Color.sun)
        }
    }

    private var message: String {
        switch store.storage {
        case .temporary: "临时浏览中，退出后本次记录不会保存。"
        case .unsaved: "写入失败，改动暂留在本次使用中。请检查储存空间后重试。"
        case .changedElsewhere: "本机护照已被修改，已保留原文件和当前草稿。"
        case .ready: ""
        }
    }
}
