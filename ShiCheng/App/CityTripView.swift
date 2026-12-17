import SwiftUI

struct SelectionIndex: View {
    let plans: Bool
    @Environment(TravelStore.self) private var store

    var body: some View {
        Screen {
            Text(plans ? "选一套，再按心情改" : "今天想怎么玩？").font(.title.bold())
            Text(plans ? "只添加尚未安排的地点，原来的顺序与日期会保留。" : "每个主题都能单独查地点、收藏和排行程。")
                .font(.subheadline).foregroundStyle(.secondary)
            ForEach(plans ? store.city.plans : store.city.themes) { group in
                NavigationLink(value: plans ? Panel.dayIdea(group.id) : Panel.collection(group.id)) {
                    VStack(alignment: .leading, spacing: 0) {
                        Photo(group.image).frame(height: 132)
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(group.title).font(.title3.bold())
                                Spacer()
                                Text("\(group.ids.count) 处").font(.caption.weight(.medium))
                                Image(systemName: "chevron.right").font(.caption.bold())
                            }
                            Text(group.summary).font(.subheadline).lineSpacing(3).foregroundStyle(.secondary)
                        }
                        .padding(17)
                    }
                    .paperCard().clipShape(RoundedRectangle(cornerRadius: 26))
                    .contentShape(Rectangle())
                    .multilineTextAlignment(.leading)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("collection." + group.id)
            }
        }
        .navigationTitle(plans ? "一日玩法" : "按兴趣逛")
    }
}

struct TransferView: View {
    let from: Destination
    let to: Destination
    @Environment(TravelStore.self) private var store

    private var directions: URL? {
        if #available(iOS 18.4, *) {
            return store.city.directions(from: from, to: to, unified: true)
        }
        return store.city.directions(from: from, to: to, unified: false)
    }

    var body: some View {
        let leg = store.city.transfer(from: from, to: to)
        let walk = leg?.mode == .walking
        VStack(alignment: .leading, spacing: 5) {
            if let tip = leg?.tip {
                Text(tip).font(.subheadline).lineSpacing(3).foregroundStyle(.secondary)
                    .accessibilityIdentifier("transfer.tip." + to.id)
            }
            if let url = directions {
                Link(destination: url) {
                    Label(walk ? "查两站间步行" : "查两站间公共交通",
                          systemImage: walk ? "figure.walk" : "tram.fill")
                        .font(.subheadline.bold()).frame(minHeight: 44)
                }
                .accessibilityLabel("从\(from.name)到\(to.name)查交通")
                .accessibilityIdentifier("transfer." + to.id)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 12)
        .overlay(alignment: .leading) { Capsule().fill(Color.sun).frame(width: 3) }
        .padding(.horizontal, 12)
    }
}

struct SelectionDetail: View {
    let id: String
    let plan: Bool
    @Environment(TravelStore.self) private var store
    @State private var choosing = false
    @State private var selectedChoice: String?

    private func choiceStrip(_ choices: [ThemeChoice]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ChoicePill(label: "全部", active: selectedChoice == nil) { selectedChoice = nil }
                    .accessibilityIdentifier("selection.all")
                ForEach(choices) { choice in
                    ChoicePill(label: choice.title, active: selectedChoice == choice.id) {
                        selectedChoice = selectedChoice == choice.id ? nil : choice.id
                    }
                    .accessibilityIdentifier("selection.choice." + choice.id)
                }
            }
        }
    }

    var body: some View {
        if let group = (plan ? store.city.plans : store.city.themes).first(where: { $0.id == id }) {
            let choice = group.choices?.first { $0.id == selectedChoice }
            let stops = store.city.items(choice?.ids ?? group.ids)
            let remaining = stops.filter { store.trip.day(of: $0.id) == nil }
            Screen {
                Photo(group.image).frame(height: 170)
                    .clipShape(RoundedRectangle(cornerRadius: 26))
                Text(group.title).font(.largeTitle.bold())
                if !plan, let choices = group.choices {
                    choiceStrip(choices)
                }
                Text(choice?.tip ?? group.summary).lineSpacing(5)
                    .accessibilityIdentifier("selection.tip")
                if plan {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(stops.count) 站 · 约 \(Destination.duration(stops.reduce(0) { $0 + $1.minutes }))")
                            .font(.headline)
                        Text("仅估算停留，交通、排队和用餐另留时间。请逐站核对当天开放及门票。")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16).paperCard(22)
                    if !remaining.isEmpty, remaining.count < stops.count {
                        NavigationLink(value: Panel.trip) {
                            Label("已安排 \(stops.count - remaining.count) 站 · 查看行程", systemImage: "checkmark.circle")
                                .font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                                .paperCard()
                        }
                        .accessibilityIdentifier("ideas.trip")
                    }
                }
                ForEach(Array(stops.enumerated()), id: \.element.id) { index, place in
                    if plan && index > 0 { TransferView(from: stops[index - 1], to: place) }
                    DestinationRow(place: place)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if plan {
                    Group {
                        if remaining.isEmpty {
                            NavigationLink(value: Panel.trip) {
                                Label("已安排 \(stops.count) 站 · 查看行程", systemImage: "checkmark.circle")
                            }
                            .accessibilityIdentifier("ideas.trip")
                        } else {
                            Button { choosing = true } label: {
                                Label("加入 \(remaining.count) 站到行程", systemImage: "calendar.badge.plus")
                            }
                            .accessibilityIdentifier("ideas.add")
                        }
                    }
                    .buttonStyle(SunButtonStyle())
                    .padding(.horizontal, 18).padding(.vertical, 8)
                    .background(.ultraThinMaterial)
                }
            }
            .navigationTitle(plan ? "一日玩法" : "主题精选")
            .sheet(isPresented: $choosing) { DayChooser(title: group.title, ids: group.ids) }
        } else {
            ContentUnavailableView("内容已更新", systemImage: "book.closed")
        }
    }
}

struct CityTripView: View {
    @Environment(TravelStore.self) private var store
    @State private var editingDates = false
    @State private var showBookings = false
    @State private var pending: Destination?
    @State private var replacing: Destination?

    private var trip: CityTrip { store.trip }

    var body: some View {
        let items = store.city.items(trip.currentIDs)
        Screen {
            HStack(alignment: .firstTextBaseline) {
                Text("北京行程").font(.title.bold())
                Spacer()
                if trip.count > 0 {
                    ShareLink(item: trip.summary(in: store.city)) {
                        Label("分享", systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("trip.share")
                }
            }
            Button { editingDates = true } label: {
                HStack {
                    Image(systemName: "calendar")
                    VStack(alignment: .leading, spacing: 4) {
                        Text(trip.start.map { "首日 · " + CityTrip.label($0) } ?? "选出发日期")
                            .font(.headline)
                        Text("按北京时间推算预约和闭馆提示").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.caption.bold())
                }
                .multilineTextAlignment(.leading)
                .padding(17).paperCard(21)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("trip.date")
            bookingAgenda
            dayStrip
            if let date = trip.date(trip.current) {
                Text(CityTrip.label(date)).font(.headline)
            }
            if items.isEmpty {
                VStack(spacing: 14) {
                    Photo("bjKunming").frame(height: 124)
                        .clipShape(RoundedRectangle(cornerRadius: 19))
                    Text("第 \(trip.current) 天，想去哪里？").font(.title3.bold())
                    Text("从景点详情加一站，或挑一套一日玩法。每一天都能调整顺序。")
                        .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    addControls
                }
                .padding(18).paperCard()
            } else {
                daySummary(items)
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { TransferView(from: items[index - 1], to: item) }
                    station(item)
                }
                addControls
            }
            Text("行程只保存在这台设备。「已核对」是自己的提醒标记，不代表出票。分享只含路线和公开攻略。")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .navigationTitle("我的行程")
        .sheet(isPresented: $editingDates) { StartPicker(current: trip.start) }
        .sheet(item: $replacing) { ReplacementPicker(original: $0) }
        .alert("从行程移除地点？", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), presenting: pending) { place in
            Button("移除", role: .destructive) { store.updateTrip { $0.remove(place.id) } }
            Button("取消", role: .cancel) {}
        } message: { place in
            Text("移除「\(place.name)」及这次核对标记。收藏和足迹会保留。")
        }
    }

    @ViewBuilder
    private var bookingAgenda: some View {
        let checks = trip.bookingChecks(in: store.city)
        if !checks.isEmpty {
            let conflicts = checks.filter(\.conflict).count
            VStack(alignment: .leading, spacing: 8) {
                Button { showBookings.toggle() } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            Label("全程订票提醒 · \(checks.count)", systemImage: "ticket")
                                .font(.headline)
                            Text(conflicts > 0 ? "\(conflicts) 处需确认开放范围或日期" : "按参考放票日期查看待办")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(minHeight: 44)
                        Spacer()
                        Image(systemName: showBookings ? "chevron.up" : "chevron.down")
                            .font(.subheadline)
                    }
                    .multilineTextAlignment(.leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("trip.bookings")
                .accessibilityValue(showBookings ? "已展开" : "已收起")
                if showBookings {
                    ForEach(checks) { check in
                        Divider().padding(.top, 8)
                        NavigationLink(value: Panel.destination(check.id)) {
                            VStack(alignment: .leading, spacing: 7) {
                                Text("第 \(check.day) 天 · \(check.item.name)")
                                    .font(.subheadline.bold())
                                Text(check.message)
                                    .font(.subheadline)
                                    .foregroundStyle(check.conflict ? Color.primary : Color.secondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
                            .multilineTextAlignment(.leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("trip.booking." + check.id)
                    }
                    Text("按北京日期列出未核对的预约、闭馆和景区开放提醒。请自行查票，标记已核对后从清单移除。")
                        .font(.footnote).foregroundStyle(.secondary).padding(.top, 6)
                }
            }
            .padding(.horizontal, 17).padding(.vertical, 12).paperCard(21)
        }
    }

    private var dayStrip: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(CityTrip.range, id: \.self) { day in
                        let selected = trip.current == day
                        Button { store.updateTrip { $0.select(day) } } label: {
                            VStack(spacing: 4) {
                                Text("第 \(day) 天").font(.subheadline.bold())
                                Text("\(trip.days[day]?.count ?? 0) 站").font(.caption)
                            }
                            .padding(.horizontal, 15).padding(.vertical, 11)
                            .foregroundStyle(selected ? Color.ink : Color.primary)
                            .background(selected ? Color.sun : Color.paper, in: RoundedRectangle(cornerRadius: 19))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("trip.day.\(day)")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .id(day)
                    }
                }
            }
            .onChange(of: trip.current, initial: true) { _, day in reader.scrollTo(day, anchor: .center) }
        }
    }

    private func daySummary(_ items: [Destination]) -> some View {
        let time = items.reduce(0) { $0 + $1.minutes }
        let open = items.filter { !trip.reviewed.contains($0.id) }.count
        return VStack(alignment: .leading, spacing: 7) {
            Text("\(items.count) 站 · 停留约 \(Destination.duration(time))").font(.title3.bold())
            Text("不含交通和排队 · \(open) 处待核对")
                .font(.subheadline).foregroundStyle(.secondary)
            if items.count > 1 {
                Text("点两站之间的链接，会用地图查询这两个地点。请核对实际门区和线路。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if let caution = trip.caution(in: store.city) {
                Label(caution, systemImage: "clock.badge.exclamationmark")
                    .font(.footnote.weight(.medium))
            }
        }
    }

    private func station(_ place: Destination) -> some View {
        let index = trip.currentIDs.firstIndex(of: place.id) ?? 0
        let seen = trip.reviewed.contains(place.id)
        let verifyOpening = place.notice?.affects(trip.date(trip.current)) == true
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                NavigationLink(value: Panel.destination(place.id)) {
                    HStack(spacing: 10) {
                        Text("\(index + 1)").font(.headline.bold()).monospacedDigit()
                            .frame(width: 32, height: 32)
                            .foregroundStyle(Color.ink).background(Color.sun, in: Circle())
                        VStack(alignment: .leading, spacing: 5) {
                            Text(place.name).font(.headline)
                            Text("\(place.district) · \(place.duration)")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .multilineTextAlignment(.leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("trip.place." + place.id)
                Menu {
                    Button("上移一站", systemImage: "arrow.up") {
                        store.updateTrip { $0.shift(place.id, by: -1) }
                    }
                    .disabled(index == 0)
                    Button("下移一站", systemImage: "arrow.down") {
                        store.updateTrip { $0.shift(place.id, by: 1) }
                    }
                    .disabled(index + 1 >= trip.currentIDs.count)
                    Menu("移到另一天") {
                        ForEach(CityTrip.range.filter { $0 != trip.current }, id: \.self) { day in
                            Button("第 \(day) 天") { store.updateTrip { $0.move(place.id, to: day) } }
                        }
                    }
                    Button("换个去处", systemImage: "arrow.triangle.2.circlepath") { replacing = place }
                    Button("移出行程", systemImage: "trash", role: .destructive) { pending = place }
                } label: {
                    Image(systemName: "ellipsis.circle").font(.title2).frame(width: 44, height: 44)
                }
                .accessibilityLabel("调整" + place.name)
                .accessibilityIdentifier("trip.edit." + place.id)
            }
            if let ticket = place.ticket {
                Text([ticket.mode, ticket.bookingWindow, ticket.channel].compactMap { $0 }.joined(separator: " · "))
                    .font(.subheadline).foregroundStyle(.secondary)
            } else {
                Text(place.mode + " · 请核实开放和入场方式").font(.subheadline).foregroundStyle(.secondary)
            }
            if let note = trip.reminder(place, on: trip.current) {
                Label(note, systemImage: "bell").font(.footnote.bold())
                    .accessibilityIdentifier("trip.notice." + place.id)
            }
            if !seen, place.has("需预约") || verifyOpening {
                Button { replacing = place } label: {
                    Label(verifyOpening ? "开放有变？换个去处" : "没约上？换个去处", systemImage: "arrow.triangle.2.circlepath")
                        .font(.subheadline.bold()).frame(minHeight: 44)
                }
                .accessibilityIdentifier("trip.swap." + place.id)
            }
            Divider()
            HStack {
                Button { store.updateTrip { $0.toggleReview(place.id) } } label: {
                    Label(seen ? "已核对" : "标记已核对", systemImage: seen ? "checkmark.circle.fill" : "circle")
                        .frame(minHeight: 44)
                }
                .accessibilityAddTraits(seen ? .isSelected : [])
                .accessibilityIdentifier("trip.review." + place.id)
                Spacer()
                if let url = place.mapURL {
                    Link(destination: url) { Label("查地图", systemImage: "map").frame(minHeight: 44) }
                }
            }
            .font(.subheadline.weight(.semibold))
        }
        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 5)
        .paperCard(24)
    }

    private var addControls: some View {
        VStack(spacing: 6) {
            NavigationLink(value: Panel.directory()) {
                Label("添加地点", systemImage: "plus")
            }
            .buttonStyle(SunButtonStyle())
            .accessibilityIdentifier("trip.add")
            NavigationLink("挑一套一日玩法", value: Panel.dayIdeas)
                .font(.headline).frame(minHeight: 46)
                .accessibilityIdentifier("trip.ideas")
        }
    }
}

private struct ReplacementPicker: View {
    let original: Destination
    @Environment(TravelStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var pending: Destination?

    var body: some View {
        let choices = store.trip.replacements(for: original, in: store.city)
        NavigationStack {
            Screen {
                Text("替换「\(original.name)」").font(.title2.bold())
                Text(original.ticket == nil ? "看看同区精选，注意两站间的车程。已在行程中的地点不会重复出现。" : "先看备选的开放和预约要求，再决定要不要换。已在行程中的地点不会重复出现。")
                    .font(.subheadline).foregroundStyle(.secondary)
                if choices.isEmpty {
                    ContentUnavailableView("备选已在行程中", systemImage: "calendar.badge.checkmark",
                                           description: Text("可以返回行程移走这一站，再从景点大全挑一个新去处。"))
                }
                ForEach(choices) { place in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            PlaceArtwork(place: place, size: 52)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(place.name).font(.headline)
                                Text("\(place.district) · 约 \(place.duration)").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Text(place.idea).font(.subheadline).lineSpacing(3)
                        Text(place.mode + " · " + (place.ticket?.price ?? "请核实开放和入场方式"))
                            .font(.subheadline.weight(.medium))
                        if let note = store.trip.reminder(place, on: store.trip.current) {
                            Label(note, systemImage: "bell").font(.footnote.bold())
                        }
                        DisclosureGroup("先核对入场办法") {
                            if let notice = place.notice {
                                Text(notice.detail)
                                Link("查看公告来源 ↗", destination: notice.url)
                            }
                            VStack(alignment: .leading, spacing: 9) {
                                if let advice = place.ticket {
                                    Text(advice.how)
                                    Text(advice.tip)
                                } else if let entry = place.entry {
                                    Text(entry.note)
                                } else if let unit = place.freeUnit {
                                    Text("「\(unit.name)」列入免费名录，另查预约和特展。")
                                }
                                Link("查看参观资料 ↗", destination: place.ticket?.url ?? place.entry?.url ?? place.source)
                                    .frame(minHeight: 44)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .font(.subheadline)
                        .accessibilityIdentifier("replacement.detail." + place.id)
                        Button { pending = place } label: {
                            Text("换到这一站").font(.subheadline.bold())
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(Color.canvas, in: Capsule())
                        }
                        .accessibilityIdentifier("replacement.choose." + place.id)
                    }
                    .padding(16).paperCard()
                }
            }
            .navigationTitle("换个去处")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
            }
        }
        .alert("确认换站？", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), presenting: pending) { place in
            Button("确认替换") {
                let city = store.city
                store.updateTrip { _ = $0.replace(original.id, with: place.id, in: city) }
                dismiss()
            }
            Button("取消", role: .cancel) {}
        } message: { place in
            Text("用「\(place.name)」替换「\(original.name)」。保留其他站的顺序和核对标记。请重新确认交通，已订的票需自己退改。")
        }
    }
}

private struct StartPicker: View {
    let current: Date?
    @State private var date: Date
    @Environment(TravelStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    init(current: Date?) {
        self.current = current
        _date = State(initialValue: current ?? Date())
    }

    var body: some View {
        NavigationStack {
            Screen {
                DatePicker("行程第一天", selection: $date, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .environment(\.timeZone, CityTrip.calendar.timeZone)
                    .environment(\.locale, Locale(identifier: "zh_CN"))
                    .padding(7).paperCard()
                Text("按北京时间安排第 1 至 7 天。日期变化时清除已核对标记，方便重新查票。")
                    .font(.footnote).foregroundStyle(.secondary)
                Button("设为出发日") {
                    store.updateTrip { $0.setStart(date) }
                    dismiss()
                }
                .buttonStyle(SunButtonStyle())
                .accessibilityIdentifier("trip.confirmDate")
                if current != nil {
                    Button("暂不定日期") {
                        store.updateTrip { $0.setStart(nil) }
                        dismiss()
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            .navigationTitle("出发日期")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
            }
        }
    }
}
