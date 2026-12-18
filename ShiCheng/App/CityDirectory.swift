import SwiftUI

struct ChoicePill: View {
    let label: String
    let active: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label).font(.subheadline.weight(.semibold))
                .foregroundStyle(active ? Color.ink : Color.primary)
                .padding(.horizontal, 14).frame(minHeight: 37)
                .background(active ? Color.sun : Color.paper, in: Capsule())
                .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

struct DistrictIndex: View {
    @Environment(TravelStore.self) private var store

    var body: some View {
        Screen {
            Text("今天逛哪一区？").font(.title.bold())
            Text("从你住的区域或最想去的地方开始。列表先推荐四个去处，点进各区还能查全部地点。")
                .font(.subheadline).foregroundStyle(.secondary)
            ForEach(store.city.areas) { area in
                NavigationLink(value: Panel.area(area.name)) {
                    districtRow(area)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("areas." + area.name)
            }
        }
        .navigationTitle("北京 16 区")
    }

    private func districtRow(_ area: DistrictGuide) -> some View {
        let count = store.city.places.filter { $0.district == area.name }.count
        return HStack(spacing: 12) {
            if let first = area.picks.first, let place = store.city.place(first) {
                PlaceArtwork(place: place, size: 64)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(area.name).font(.headline.bold())
                    Text("\(count) 处").font(.caption).foregroundStyle(.secondary)
                }
                Text(area.headline).font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").font(.caption.bold())
        }
        .multilineTextAlignment(.leading)
        .padding(13).paperCard(23)
        .contentShape(Rectangle())
    }
}

struct CityDirectory: View {
    @Environment(TravelStore.self) private var store
    @Environment(\.dynamicTypeSize) private var type
    @State private var query = ""
    @State private var district: String?
    @State private var kind: String?
    @State private var filters: Set<String>
    @FocusState private var editing: Bool

    init(kind: String? = nil, detailed: Bool = false, district: String? = nil, discoveries: Bool = false) {
        _kind = State(initialValue: kind)
        _district = State(initialValue: district)
        _filters = State(initialValue: discoveries ? ["找一找"] : detailed ? ["有攻略"] : [])
    }

    var body: some View {
        let results = store.city.search(query, kind: kind, district: district, filters: filters)
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("搜故宫、5A、烤鸭…", text: $query)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                    .focused($editing).submitLabel(.search).onSubmit { editing = false }
                    .accessibilityIdentifier("city.query")
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).frame(width: 40, height: 44)
                    }
                    .accessibilityLabel("清空搜索")
                }
            }
            .padding(.horizontal, 15)
            .frame(minHeight: 48).paperCard(22)
            .padding(.horizontal, 17).padding(.vertical, 9)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 11) {
                        Color.clear.frame(height: 1).id("top")
                        criteria
                        if let district, query.isEmpty, kind == nil, filters.isEmpty,
                           let area = store.city.areas.first(where: { $0.name == district }) {
                            areaNote(area)
                        }
                        HStack {
                            Text("\(results.count) 个地点")
                                .font(.headline).accessibilityIdentifier("guide.count")
                            Spacer()
                            if district != nil || kind != nil || !filters.isEmpty || !query.isEmpty {
                                Button("清除筛选") { reset() }.font(.subheadline.bold())
                                    .accessibilityIdentifier("guide.reset")
                            }
                        }
                        if filters.contains("5A景区") || filters.contains("A级景区") {
                            Text("依据市文旅局等级名录和区文旅局公告，可再搜 4A、3A 等级。开放范围和门票另查。")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        if filters.contains("开放公告") {
                            Text("这里只列精选公告，包括局部停运。请看公告日期与范围，出发前再查最新安排。")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        Text(filters.contains("找一找") ? "先读现场问题，找到线索后展开答案。无需签到或开启定位。" : "「有攻略」含具体步骤和备选去处。免票地点也可能需预约，特展与体验另查。")
                            .font(.caption).foregroundStyle(.secondary)
                        if results.isEmpty {
                            ContentUnavailableView {
                                Label("没找到匹配的地方", systemImage: "magnifyingglass")
                            } description: {
                                Text("试试地名、别名，或者减少筛选条件。")
                            } actions: {
                                Button("查看全部地点") { reset() }.buttonStyle(SunButtonStyle())
                            }
                        }
                        ForEach(results) { place in
                            DestinationRow(place: place, questionFirst: filters.contains("找一找"))
                        }
                    }
                    .padding(.horizontal, 17).padding(.bottom, 25)
                    .frame(maxWidth: 610).frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: query) { _, _ in proxy.scrollTo("top", anchor: .top) }
            }
        }
        .background(Color.canvas)
        .navigationTitle(filters.contains("找一找") ? "现场找一找" : district ?? "北京景点大全")
    }

    private func areaNote(_ area: DistrictGuide) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Text(area.headline).font(.title3.bold())
            Text(area.summary).font(.subheadline).lineSpacing(4)
            Divider()
            Label(area.tip, systemImage: "lightbulb")
                .font(.footnote).lineSpacing(3).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18).paperCard(23)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("area.advice")
    }

    private var criteria: some View {
        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ChoicePill(label: "全部", active: kind == nil) { kind = nil }
                    ForEach(CityGuide.kinds, id: \.self) { label in
                        ChoicePill(label: label, active: kind == label) { kind = kind == label ? nil : label }
                            .accessibilityIdentifier("guide.kind." + label)
                    }
                }
            }
            let layout = type.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(spacing: 8))
            layout {
                Menu {
                    Button("全北京") { district = nil }
                    ForEach(CityGuide.districts, id: \.self) { name in
                        Button(name) { district = name }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(district ?? "全北京").font(.subheadline.bold())
                        Image(systemName: "chevron.down").font(.caption2.bold())
                    }
                    .padding(.horizontal, 12).frame(minHeight: 37)
                    .foregroundStyle(district == nil ? Color.primary : Color.ink)
                    .background(district == nil ? Color.paper : Color.sun, in: Capsule())
                }
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityIdentifier("guide.district")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(CityGuide.filters, id: \.self) { key in
                            ChoicePill(label: key, active: filters.contains(key)) {
                                if !filters.insert(key).inserted { filters.remove(key) }
                            }
                            .accessibilityIdentifier("guide.filter." + key)
                        }
                    }
                }
            }
        }
    }

    private func reset() {
        editing = false
        query = ""
        kind = nil
        filters = []
        district = nil
    }
}

struct TicketGuide: View {
    @Environment(TravelStore.self) private var store
    @State private var chosenDay: Date?

    private var day: Date {
        if let chosenDay { return chosenDay }
        if let planned = store.trip.date(store.trip.current) { return planned }
        let today = CityTrip.calendar.startOfDay(for: Date())
        return CityTrip.calendar.date(byAdding: .day, value: 7, to: today) ?? today
    }

    var body: some View {
        Screen {
            VStack(alignment: .leading, spacing: 12) {
                Text("哪天放票？").font(.title.bold())
                Text("选预计参观日，倒推常规放票日期。北京时间，节假日和临时调整另查。")
                    .font(.subheadline).foregroundStyle(.secondary)
                DatePicker("参观日", selection: Binding(get: { day }, set: { chosenDay = $0 }), displayedComponents: .date)
                    .environment(\.timeZone, CityTrip.calendar.timeZone)
                    .environment(\.locale, Locale(identifier: "zh_CN"))
                    .accessibilityIdentifier("tickets.date")
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        quickDay("今天", offset: 0)
                        quickDay("明天", offset: 1)
                        quickDay("一周后", offset: 7)
                    }
                }
                .scrollIndicators(.hidden)
            }
            .padding(18).paperCard()
            NavigationLink(value: Panel.directory(nil, detailed: true)) {
                Label("查更多景点的门票与入场办法", systemImage: "magnifyingglass")
            }
            .buttonStyle(SunButtonStyle())
            .accessibilityIdentifier("tickets.search")
            if let group = store.city.themes.first(where: { $0.title == "今天没预约" }) {
                NavigationLink(value: Panel.collection(group.id)) {
                    HStack {
                        Label("今天没预约？看看这 \(group.ids.count) 个去处", systemImage: "figure.walk")
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right").font(.caption.bold())
                    }
                    .font(.subheadline.bold()).multilineTextAlignment(.leading)
                    .padding(16).frame(minHeight: 48).paperCard()
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("tickets.walkIn")
            }
            Text("常用预约时间").font(.title2.bold())
            VStack(spacing: 0) {
                ForEach(store.city.bookingOrder(on: day)) { place in
                    if let advice = place.ticket, let lead = advice.lead,
                       let date = CityTrip.calendar.date(byAdding: .day, value: -lead, to: day) {
                        NavigationLink(value: Panel.destination(place.id, visit: day)) {
                            ticketRow(place, advice: advice, date: date)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("ticket." + place.id)
                        Divider().padding(.leading, 18)
                    }
                }
            }
            .paperCard()
            VStack(alignment: .leading, spacing: 14) {
                Text("用京通找景区票").font(.headline)
                Text("在京通里搜「景区购票」，选景区，再到场馆的官方渠道核对证件、日期和票种。未收录的场馆请查看详情中的资料。")
                Link("查看北京市购票说明 ↗", destination: store.city.sources.booking)
                if let flag = store.city.tips.first(where: { $0.title.contains("升旗") }) {
                    Link("查天安门升降旗时间 ↗", destination: flag.url)
                }
            }
            .font(.subheadline).lineSpacing(4).padding(18).paperCard()
            Text("资料核对 \(store.city.checked) · 无实时余票。拾城不代订，不收证件或票款。")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .navigationTitle("门票预约")
    }

    private func quickDay(_ label: String, offset: Int) -> some View {
        let calendar = CityTrip.calendar
        let today = calendar.startOfDay(for: Date())
        let visit = calendar.date(byAdding: .day, value: offset, to: today) ?? today
        return ChoicePill(label: label, active: calendar.isDate(day, inSameDayAs: visit)) {
            chosenDay = visit
        }
        .accessibilityIdentifier("tickets.offset.\(offset)")
    }

    private func ticketRow(_ place: Destination, advice: VisitAdvice, date: Date) -> some View {
        let calendar = CityTrip.calendar
        let today = calendar.startOfDay(for: Date())
        let sameDay = calendar.isDate(day, inSameDayAs: today) ? advice.sameDay : nil
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text(place.name).font(.headline)
                if day < today {
                    Text("参观日已过，请重新选一天").font(.subheadline)
                } else if let sameDay {
                    Text(sameDay).font(.subheadline.weight(.medium))
                } else if date < today {
                    Text("已到参考预约期，去官方渠道查票").font(.subheadline)
                } else {
                    Text(CityTrip.label(date) + (advice.time.map { " " + $0 } ?? " 起查"))
                        .font(.subheadline.weight(.medium))
                }
                Text(advice.mode + " · 提前 \(advice.lead ?? 0) 天")
                    .font(.footnote).foregroundStyle(.secondary)
                if let closed = advice.closed, abs(closed) + 1 == CityTrip.calendar.component(.weekday, from: day),
                   let note = advice.closureNote {
                    Label(note + "，请复核", systemImage: "exclamationmark.circle")
                        .font(.footnote.bold()).foregroundStyle(.orange)
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
        }
        .padding(16).contentShape(Rectangle())
    }
}

struct VisitorTips: View {
    @Environment(TravelStore.self) private var store

    var body: some View {
        Screen {
            Text("到北京之前").font(.largeTitle.bold())
            ForEach(store.city.tips) { tip in
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 13) {
                        Text(tip.first)
                        Text(tip.second)
                        Link(tip.label + " ↗", destination: tip.url).font(.subheadline.bold())
                    }
                    .font(.body).lineSpacing(5)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12)
                } label: {
                    Text(tip.title).font(.headline)
                }
                .padding(18).paperCard(22)
            }
            VStack(alignment: .leading, spacing: 16) {
                Text("指南资料").font(.headline)
                Link("北京市文旅局 · 查询等级景区名录 ↗", destination: store.city.sources.grades)
                Link("北京旅游网 · 景点资料索引 ↗", destination: store.city.sources.scenic)
                Link("北京市文物局 · 博物馆名录 ↗", destination: store.city.sources.museums)
                Text("核对日期 \(store.city.checked)。名录收录不保证当天开放，图片为主题示意。地点与游玩时间由拾城编辑整理，实时交通和余票请另行确认。")
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline).padding(18).paperCard()
        }
        .navigationTitle("出行贴士")
    }
}

struct VisitedPlaces: View {
    @Environment(TravelStore.self) private var store

    var body: some View {
        let visited = store.trip.visits.sorted { $0.value > $1.value }.map(\.key)
        Screen {
            Text("去过 \(visited.count) 处").font(.largeTitle.bold())
            Text("在地点详情里点「去过」即可留下足迹，无需定位。漫游路线的打卡与徽章保留在护照里。")
                .font(.subheadline).foregroundStyle(.secondary)
            NavigationLink(value: Panel.directory()) {
                Label("找去过的地方", systemImage: "magnifyingglass")
            }
            .buttonStyle(SunButtonStyle())
            ForEach(store.city.items(visited)) { place in
                DestinationRow(place: place)
            }
        }
        .navigationTitle("北京足迹")
    }
}
