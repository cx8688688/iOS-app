import SwiftUI

struct PlaceDirectory: View {
    let searching: Bool
    @Environment(TravelStore.self) private var store
    @State private var query = ""
    @State private var category: Category?
    @FocusState private var focused: Bool

    var body: some View {
        let results = searching
            ? store.guide.directory(in: store.trail.cityID, query: query, category: category)
            : [RoutePlaces(trail: store.trail, places: store.trail.search(query, category: category))]
                .filter { !$0.places.isEmpty }
        Screen {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("搜景点、街巷或美食", text: $query)
                    .focused($focused)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .accessibilityIdentifier("search.query")
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("清空搜索")
                }
            }
            .padding(.leading, 15)
            .padding(.trailing, 5)
            .frame(minHeight: 50)
            .paperCard(25)
            Picker("分类", selection: $category) {
                Text("全部").tag(nil as Category?)
                ForEach(Category.allCases, id: \.self) { item in
                    Text(item.title).tag(Optional(item))
                }
            }
            .pickerStyle(.segmented)
            if results.isEmpty {
                ContentUnavailableView {
                    Label("没有找到地点", systemImage: "magnifyingglass")
                } description: {
                    Text("换个关键词，或查看\(store.trail.city)全部地点。")
                } actions: {
                    Button("清除筛选") {
                        category = nil
                        query = ""
                    }
                    .accessibilityIdentifier("search.reset")
                }
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(results) { section in
                        if searching {
                            Text(section.trail.theme.title + " · " + section.trail.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityAddTraits(.isHeader)
                        }
                        ForEach(section.places) { spot in
                            HStack(spacing: 0) {
                                NavigationLink(value: Panel.detail(spot.id, route: section.id)) {
                                    PlaceRow(spot: spot)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("result." + spot.id)
                                Bookmark(spot: spot, route: section.trail).padding(.trailing, 10)
                            }
                            .paperCard(22)
                        }
                    }
                }
            }
        }
        .navigationTitle(searching ? "搜索" : "沿途发现")
        .onAppear { focused = searching && query.isEmpty }
    }
}

private struct PlaceRow: View {
    let spot: Spot
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        HStack(spacing: 14) {
            if !size.isAccessibilitySize {
                Photo(spot.image)
                    .frame(width: 74, height: 78)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(spot.category.title)
                    .foregroundStyle(.secondary)
                    .font(.caption)
                Text(spot.name).font(.headline)
                Text(spot.caption)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 12)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct SavedScreen: View {
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router

    var body: some View {
        let saved = store.guide.favorites(in: store.passport)
        Screen {
            PageTitle("收藏") {
                Button { router.panel = store.trail.cityID == "beijing" ? .directory() : .search } label: {
                    RoundIcon(symbol: "magnifyingglass")
                }
                    .accessibilityLabel("搜索地点和美食")
            }
            if !store.trip.favorites.isEmpty {
                Text("北京指南 · \(store.trip.favorites.count) 个收藏")
                    .font(.headline).foregroundStyle(.secondary)
                ForEach(store.city.items(store.trip.favorites)) { place in
                    DestinationRow(place: place, root: true)
                }
            }
            if saved.isEmpty && store.trip.favorites.isEmpty {
                VStack(spacing: 0) {
                    PhotoFan(photos: store.trail.fan)
                        .padding(.horizontal, 25)
                    VStack(spacing: 12) {
                        Text("留给下一次出发")
                            .font(.title2.bold())
                        Text("点一下书签，把想看的街巷和想尝的味道放在一起。")
                            .multilineTextAlignment(.center)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineSpacing(4)
                        Button(store.trail.cityID == "beijing" ? "看看北京景点" : "去看看沿途发现") {
                            router.panel = store.trail.cityID == "beijing" ? .directory() : .places
                        }
                            .buttonStyle(SunButtonStyle())
                            .padding(.top, 10)
                            .accessibilityIdentifier("saved.explore")
                    }
                    .padding(24)
                    .paperCard(28)
                    .padding(.top, -33)
                }
                .padding(.top, 33)
            } else {
                ForEach(saved) { group in
                    Text("\(group.trail.city) · \(group.trail.title) · \(group.places.count) 个收藏")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(group.places) { spot in
                        HStack(spacing: 0) {
                            Button { router.panel = .detail(spot.id, route: group.id) } label: {
                                PlaceRow(spot: spot)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("saved." + spot.id)
                            Bookmark(spot: spot, route: group.trail).padding(.trailing, 10)
                        }
                        .paperCard(22)
                    }
                }
            }
        }
    }
}

struct DetailScreen: View {
    let spot: Spot
    let stop: Stop
    let trail: Trail
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router

    var body: some View {
        let isFood = spot.category == .food
        Screen {
            Photo(spot.image)
                .aspectRatio(1.25, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 27, style: .continuous))
                .overlay(alignment: .topTrailing) { Bookmark(spot: spot, route: trail).padding(10) }
            VStack(alignment: .leading, spacing: 10) {
                Text(trail.city + " · " + trail.theme.title + " · " + trail.title).font(.footnote.weight(.medium)).foregroundStyle(.secondary)
                Text(spot.caption).font(.title3.bold())
                Text(spot.story)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .lineSpacing(5)
                if isFood {
                    Text("配料依店家而异，点单前请确认。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .paperCard()
            VStack(alignment: .leading, spacing: 14) {
                Label(isFood ? "去\(stop.shortName)找找" : "怎么走", systemImage: "figure.walk")
                    .font(.headline)
                Text(stop.arrival).font(.subheadline).lineSpacing(3)
                if trail.theme == .photo {
                    Label(stop.photoTip, systemImage: "camera").font(.subheadline).lineSpacing(3)
                }
                Text(stop.backup).foregroundStyle(.secondary).font(.subheadline).lineSpacing(3)
                NavigationLink(value: Panel.map(stop.id, route: trail.id)) {
                    Label("在地图查看\(stop.shortName)", systemImage: "map")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(Color.canvas, in: Capsule())
                }
                .accessibilityIdentifier("detail.map")
            }
            .padding(20)
            .paperCard()
            if !isFood && !stop.tastes.isEmpty {
                Text("到这儿吃什么").font(.title2.bold())
                ForEach(stop.tastes) { food in
                    NavigationLink(value: Panel.detail(food.id, route: trail.id)) {
                        PlaceRow(spot: food).paperCard(22)
                    }
                    .buttonStyle(.plain)
                }
            }
            Button {
                store.visitPlace(spot, on: trail)
                router.show(.walk)
            } label: {
                Text(store.trail.id != trail.id ? "切换到\(trail.city)\(trail.theme.title)线，从这里出发" : (isFood ? "去\(stop.shortName)找找" : "从这里漫游"))
            }
            .buttonStyle(SunButtonStyle())
            .accessibilityIdentifier("detail.walk")
            HStack {
                Text("图片为概念示意")
                Spacer()
                Link(destination: spot.source) {
                    Label("资料出处", systemImage: "arrow.up.right.square")
                        .frame(minHeight: 44)
                }
            }
            .foregroundStyle(.secondary)
            .font(.footnote)
        }
        .navigationTitle(spot.name)
    }
}
