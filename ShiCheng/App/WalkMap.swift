import SwiftUI
import MapKit
import CoreLocation

@MainActor
private final class LocationAccess: NSObject, ObservableObject, CLLocationManagerDelegate {
    enum Status { case hidden, requesting, visible, denied }

    @Published private(set) var status = Status.hidden
    private var manager: CLLocationManager?

    func toggle() {
        if status == .visible {
            status = .hidden
            return
        }
        let manager = self.manager ?? CLLocationManager()
        self.manager = manager
        status = .requesting
        manager.delegate = self
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else {
            refresh()
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor [weak self] in self?.refresh() }
    }

    private func refresh() {
        guard status != .hidden, let manager else { return }
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse: status = .visible
        case .notDetermined: break
        case .denied, .restricted: status = .denied
        @unknown default: status = .denied
        }
    }
}

struct WalkMap: View {
    let initialID: String
    let trail: Trail
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router
    @Environment(\.openURL) private var openURL
    @StateObject private var location = LocationAccess()
    @State private var camera: MapCameraPosition = .automatic
    @State private var selectedID: String?
    @State private var items: [String: MKMapItem] = [:]
    @State private var isLooking = false
    @State private var lookupRequest = 0
    @State private var routeRequest: String?
    @State private var walking: MKRoute?
    @State private var calculating = false
    @State private var mapMessage: String?

    private var active: Stop {
        trail.stop(selectedID ?? initialID) ?? trail.first
    }

    private var region: MKCoordinateRegion {
        let center = CLLocationCoordinate2D(latitude: trail.latitude, longitude: trail.longitude)
        return MKCoordinateRegion(center: center, latitudinalMeters: 1600, longitudinalMeters: 1900)
    }

    private var previous: Stop? {
        store.passport[trail].previousStop(before: active, in: trail)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                map
                stationPicker
                locationControls
                destination
                Text("地图和步行线路需要联网。地点来自地图搜索，请核对名称与周边环境，现场通行标识优先。打卡和文字导览可以离线使用。")
                    .foregroundStyle(.secondary)
                    .font(.footnote)
                    .lineSpacing(3)
            }
            .padding(16)
            .frame(maxWidth: 610)
            .frame(maxWidth: .infinity)
        }
        .background(Color.canvas)
        .navigationTitle("漫游地图")
        .task(id: lookupRequest) { await lookup() }
        .task(id: routeRequest) {
            if let routeRequest { await preview(to: routeRequest) }
        }
        .onChange(of: location.status) { _, status in
            if status == .visible {
                camera = .userLocation(followsHeading: false, fallback: .region(region))
            } else if status != .requesting {
                focus(on: active)
            }
        }
    }

    private var map: some View {
        Map(position: $camera) {
            if location.status == .visible { UserAnnotation() }
            if let walking {
                MapPolyline(walking.polyline)
                    .stroke(.blue, lineWidth: 5)
            }
            ForEach(trail.stops) { stop in
                if let item = items[stop.id] {
                    Annotation(stop.shortName, coordinate: item.placemark.coordinate, anchor: .bottom) {
                        Button {
                            select(stop)
                        } label: {
                            Image(systemName: stop.id == active.id ? "mappin.circle.fill" : "mappin.circle")
                                .font(.title)
                                .frame(width: 44, height: 44)
                                .foregroundStyle(Color.ink)
                                .background(stop.id == active.id ? Color.sun : .white, in: Circle())
                                .shadow(color: .black.opacity(0.16), radius: 6, y: 2)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("查看" + stop.shortName)
                    }
                }
            }
        }
        .mapControls {
            MapCompass()
            MapScaleView()
        }
        .frame(height: 295)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(alignment: .bottomTrailing) {
            Button {
                camera = .region(region)
            } label: {
                RoundIcon(symbol: "scope")
            }
            .accessibilityLabel("回到路线范围")
            .padding(12)
        }
    }

    private var stationPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 9) {
                ForEach(trail.stops) { stop in
                    let selected = stop.id == active.id
                    Button {
                        select(stop)
                    } label: {
                        Text(stop.shortName)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 18)
                            .frame(minHeight: 45)
                            .foregroundStyle(selected ? Color.ink : .primary)
                            .background(selected ? Color.sun : Color.paper, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("map." + stop.id)
                }
            }
        }
    }

    private var locationControls: some View {
        VStack(alignment: .leading, spacing: 5) {
            Button {
                location.toggle()
            } label: {
                Label(location.status == .visible ? "隐藏我的位置" : "显示我的位置",
                      systemImage: location.status == .visible ? "location.fill" : "location")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
            .accessibilityIdentifier("map.location")
            .disabled(location.status == .requesting)
            if location.status == .denied {
                Text("暂时无法显示位置。可以继续查看路线，或在系统设置里允许使用期间访问。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private var destination: some View {
        let stop = active
        return VStack(alignment: .leading, spacing: 13) {
            Text(stop.site.name).font(.title2.bold())
            Text(stop.arrival).font(.subheadline).lineSpacing(3)
            if let item = items[stop.id] {
                Label(item.name ?? stop.shortName, systemImage: "mappin.and.ellipse")
                    .font(.subheadline.weight(.medium))
                if let previous, items[previous.id] != nil {
                    if let walking {
                        let meters = Int(walking.distance.rounded())
                        let minutes = max(1, Int((walking.expectedTravelTime / 60).rounded(.up)))
                        Text("从\(previous.shortName)出发，地图估算步行 \(meters) 米，约 \(minutes) 分钟。")
                            .font(.subheadline)
                    } else if calculating {
                        ProgressView("查询步行线路")
                    } else {
                        Button("预览从\(previous.shortName)走来的路线") {
                            routeRequest = stop.id
                        }
                        .frame(minHeight: 44)
                        .font(.subheadline.weight(.semibold))
                        .accessibilityIdentifier("map.segment")
                    }
                }
            } else if isLooking {
                ProgressView("正在查询地图")
            } else {
                Text("暂未匹配到唯一地点。可在系统地图搜索并自行核对。")
                    .font(.subheadline).foregroundStyle(.secondary)
                Button("重新匹配") { lookupRequest += 1 }
                    .frame(minHeight: 44)
            }
            if let mapMessage {
                Text(mapMessage).font(.footnote).foregroundStyle(.secondary)
            }
            Button {
                openInMaps(stop)
            } label: {
                Label(items[stop.id] == nil ? "到系统地图搜索" : "打开地图步行导航", systemImage: "arrow.up.right")
            }
            .buttonStyle(SunButtonStyle())
            .accessibilityIdentifier("map.open")
            Button("从\(stop.shortName)漫游") {
                store.visitPlace(stop.site, on: trail)
                router.show(.walk)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .font(.headline)
            .accessibilityIdentifier("map.walk")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(19)
        .paperCard()
    }

    private func select(_ stop: Stop) {
        if stop.id != active.id {
            walking = nil
            routeRequest = nil
            calculating = false
            mapMessage = nil
        }
        selectedID = stop.id
        focus(on: stop)
    }

    private func focus(on stop: Stop) {
        if let result = items[stop.id] {
            camera = .region(MKCoordinateRegion(center: result.placemark.coordinate,
                                                latitudinalMeters: 700, longitudinalMeters: 700))
        } else {
            camera = .region(region)
        }
    }

    private func query(for stop: Stop) -> String {
        trail.city + "市" + trail.district + " " + stop.shortName
    }

    @MainActor
    private func lookup() async {
        isLooking = true
        if items.isEmpty { camera = .region(region) }
        for stop in [active] + trail.stops.filter({ $0.id != active.id }) {
            guard !Task.isCancelled else { return }
            if items[stop.id] != nil { continue }
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query(for: stop)
            request.region = region
            do {
                let reply = try await MKLocalSearch(request: request).start()
                guard !Task.isCancelled else { return }
                let possible = reply.mapItems.filter { item in
                    let coordinate = item.placemark.coordinate
                    return stop.acceptsMapResult(item.name, latitude: coordinate.latitude,
                                                 longitude: coordinate.longitude, in: trail)
                }
                if possible.count == 1, let item = possible.first {
                    items[stop.id] = item
                }
            } catch {
                if Task.isCancelled { return }
            }
        }
        isLooking = false
    }

    @MainActor
    private func preview(to id: String) async {
        guard active.id == id, let previous,
              let from = items[previous.id], let to = items[id] else { return }
        calculating = true
        mapMessage = nil
        let request = MKDirections.Request()
        request.transportType = .walking
        request.source = from
        request.destination = to
        do {
            let response = try await MKDirections(request: request).calculate()
            guard !Task.isCancelled, active.id == id else { return }
            if let route = response.routes.first {
                walking = route
                let rect = route.polyline.boundingMapRect
                camera = .rect(rect.insetBy(dx: -max(rect.size.width * 0.25, 450),
                                            dy: -max(rect.size.height * 0.4, 450)))
            } else {
                mapMessage = "没有可用的步行路线，请查看现场指引。"
                routeRequest = nil
            }
        } catch {
            guard !Task.isCancelled, active.id == id else { return }
            mapMessage = "暂时无法取得步行路线，仍可查看文字导览。"
            routeRequest = nil
        }
        calculating = false
    }

    private func openInMaps(_ stop: Stop) {
        if let item = items[stop.id] {
            let options = [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking]
            if item.openInMaps(launchOptions: options) { return }
        }
        var components = URLComponents()
        components.scheme = "https"
        components.host = "maps.apple.com"
        components.path = "/"
        components.queryItems = [URLQueryItem(name: "q", value: query(for: stop))]
        if let url = components.url {
            openURL(url) { accepted in
                if !accepted { mapMessage = "无法打开地图。请在地图中搜索\(query(for: stop))。" }
            }
        }
    }
}
