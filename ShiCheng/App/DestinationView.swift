import SwiftUI
import UIKit

struct DestinationView: View {
    let place: Destination
    let questionFirst: Bool
    let visit: Date?
    @State private var selectedDate: Date?
    @State private var calculating = false
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router
    @Environment(\.openURL) private var openURL
    @State private var choosing = false
    @State private var mapError = false
    @State private var copied = false
    @State private var revealed = false

    var body: some View {
        Screen {
            if let image = place.image, !questionFirst {
                Photo(image).frame(height: 185)
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .overlay(alignment: .bottomTrailing) {
                        Text("示意图").font(.caption2).foregroundStyle(.white)
                            .padding(.vertical, 4).padding(.horizontal, 8)
                            .background(.black.opacity(0.4), in: Capsule()).padding(12)
                    }
            }
            HStack(spacing: 12) {
                if place.image == nil || questionFirst { PlaceArtwork(place: place, size: 60) }
                VStack(alignment: .leading, spacing: 5) {
                    Text(place.name).font(.title.bold())
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("destination." + place.id)
                    Text("\(place.district) · \(place.kind) · 约 \(place.duration)")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                CityBookmark(place: place)
            }
            if questionFirst, let clue = place.discovery { discoveryCard(clue) }
            if let notice = place.notice { openingCard(notice) }
            Text(place.idea).lineSpacing(5).frame(maxWidth: .infinity, alignment: .leading)
            utility
            if let advice = place.ticket {
                guidance(advice)
            } else {
                basic
            }
            if !questionFirst, let clue = place.discovery { discoveryCard(clue) }
            if place.arrival != nil || place.address != nil { arrivalCard }
            if let advice = place.ticket { suggestions(advice) }
            if let walk = place.walk, let route = store.guide.trail(walk) {
                Button {
                    store.selectTrail(walk)
                    router.show(.discover)
                } label: {
                    Label("看漫游路线「\(route.title)」", systemImage: "figure.walk")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 50).paperCard()
                }
                .accessibilityIdentifier("destination.route")
            }
            references
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Group {
                if let day = store.trip.day(of: place.id) {
                    Button {
                        store.updateTrip { $0.select(day) }
                        router.panel = .trip
                    } label: {
                        Label("已在第 \(day) 天 · 查看行程", systemImage: "calendar.badge.checkmark")
                    }
                    .accessibilityIdentifier("destination.trip")
                } else {
                    Button { choosing = true } label: {
                        Label("加入行程", systemImage: "plus")
                    }
                    .accessibilityIdentifier("destination.add")
                }
            }
            .buttonStyle(SunButtonStyle())
            .padding(.horizontal, 18).padding(.vertical, 8)
            .background(.ultraThinMaterial)
        }
        .sheet(isPresented: $choosing) {
            DayChooser(title: place.name, ids: [place.id])
        }
        .alert("地图暂时打不开", isPresented: $mapError) {
            Button("复制地名") { UIPasteboard.general.string = "北京市" + place.district + " " + place.name }
            Button("取消", role: .cancel) {}
        } message: {
            Text("可以复制地名，联网后在地图里查找实际入口。")
        }
        .navigationTitle(place.ticket == nil ? "地点指南" : "游玩攻略")
    }

    private func openingCard(_ notice: OpeningNotice) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(notice.title, systemImage: "megaphone.fill")
                .font(.headline)
                .accessibilityIdentifier("destination.notice")
            Text(notice.detail).lineSpacing(4)
            Link("查看公告来源 ↗", destination: notice.url)
                .font(.subheadline.bold())
                .frame(minHeight: 44)
                .accessibilityIdentifier("destination.noticeSource")
            Text("资料核对 " + store.city.checked + " · 开放情况可能变化，请查看后续通知。")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color.sun.opacity(0.16), in: RoundedRectangle(cornerRadius: 20))
    }

    private var utility: some View {
        let seen = store.trip.visits[place.id] != nil
        return HStack(spacing: 8) {
            Button {
                guard let url = place.mapURL else { mapError = true; return }
                openURL(url) { if !$0 { mapError = true } }
            } label: {
                Label("地图查找", systemImage: "map")
                    .frame(maxWidth: .infinity, minHeight: 46).paperCard()
            }
            .accessibilityIdentifier("destination.map")
            Button { store.updateTrip { $0.toggleVisit(place.id) } } label: {
                Label(seen ? "已去过" : "去过", systemImage: seen ? "checkmark.seal.fill" : "checkmark.circle")
                    .frame(maxWidth: .infinity, minHeight: 46).paperCard()
            }
            .accessibilityAddTraits(seen ? .isSelected : [])
            .accessibilityIdentifier("destination.visit")
            .sensoryFeedback(.success, trigger: seen) { _, current in current }
        }
        .font(.subheadline.bold())
        .buttonStyle(.plain)
    }

    private func guidance(_ advice: VisitAdvice) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(advice.mode).font(.subheadline.bold()).foregroundStyle(Color.ink)
                    .padding(.horizontal, 13).padding(.vertical, 7)
                    .background(Color.sun, in: Capsule())
                Spacer(minLength: 0)
                if let time = advice.bookingWindow {
                    Text(time).font(.subheadline.bold()).monospacedDigit()
                        .accessibilityIdentifier("destination.window")
                }
            }
            Text(advice.price).font(.headline).lineSpacing(4)
            if let closure = advice.closureNote {
                Label(closure + " · 调休另查", systemImage: "calendar.badge.exclamationmark")
                    .font(.footnote.weight(.medium))
            }
            if let lead = advice.lead { bookingCalculator(lead) }
            Divider()
            let heading = place.kind == "京味美食" ? "怎么点" :
                advice.reserved ? "怎么预约" : advice.mode == "限期免票" ? "怎么入园" : advice.free ? "怎么逛" : "怎么买票"
            adviceBlock(heading, text: advice.how)
            if let channel = advice.channel {
                Button {
                    UIPasteboard.general.string = channel
                    copied = true
                } label: {
                    HStack(spacing: 9) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("查询关键词").font(.caption).foregroundStyle(.secondary)
                            Text(channel).font(.subheadline.bold()).multilineTextAlignment(.leading)
                        }
                        Spacer()
                        Label(copied ? "已复制" : "复制", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .font(.caption.bold()).layoutPriority(1)
                    }
                    .padding(13)
                    .background(Color.canvas, in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain).accessibilityIdentifier("destination.copy")
            }
            adviceBlock("出发前", text: advice.tip)
            Link(destination: advice.url ?? place.source) {
                Label("查看参观资料 ↗", systemImage: "safari").font(.subheadline.bold())
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(Color.canvas, in: Capsule())
            }
            .accessibilityIdentifier("destination.source")
            Text("核对 \(store.city.checked) · 票价为参考，未接入实时余票。请在官方渠道确认开放、优惠与退改。")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .padding(19).paperCard()
    }

    private func bookingCalculator(_ lead: Int) -> some View {
        let calendar = CityTrip.calendar
        let planned = store.trip.day(of: place.id).flatMap { store.trip.date($0) }
        let today = calendar.startOfDay(for: Date())
        let day = selectedDate ?? visit ?? planned ?? calendar.date(byAdding: .day, value: lead, to: today) ?? today
        return VStack(alignment: .leading, spacing: 8) {
            if calculating || visit != nil || planned != nil {
                DatePicker("参观日", selection: Binding(get: { day }, set: { selectedDate = $0 }), displayedComponents: .date)
                    .environment(\.timeZone, calendar.timeZone)
                    .environment(\.locale, Locale(identifier: "zh_CN"))
                    .accessibilityIdentifier("destination.date")
                Text(CityTrip.bookingNote(place, visit: day))
                    .font(.subheadline.bold()).lineSpacing(3)
                    .accessibilityIdentifier("destination.release")
                Text("按北京时间估算，试算不会改动行程。")
                    .font(.footnote).foregroundStyle(.secondary)
            } else {
                Button { calculating = true } label: {
                    Label("选参观日，算哪天约", systemImage: "calendar")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity, minHeight: 46)
                }
                .accessibilityIdentifier("destination.calculate")
            }
        }
        .padding(.horizontal, 14).padding(.vertical, calculating || visit != nil || planned != nil ? 12 : 0)
        .background(Color.canvas, in: RoundedRectangle(cornerRadius: 16))
    }

    private func adviceBlock(_ title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.headline)
            Text(text).font(.body).lineSpacing(5)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func suggestions(_ advice: VisitAdvice) -> some View {
        if let alternative = store.city.place(advice.alternative) {
            Text(advice.reserved ? "没约上？换个去处" : "备选去处").font(.title3.bold())
            DestinationRow(place: alternative)
        }
        let others = store.city.items(advice.nearby.filter { $0 != advice.alternative })
        if !others.isEmpty {
            Text("还可以去").font(.title3.bold())
            ForEach(others) { DestinationRow(place: $0) }
        }
    }

    private var basic: some View {
        VStack(alignment: .leading, spacing: 13) {
            Label(place.mode, systemImage: "ticket").font(.headline)
            if let unit = place.freeUnit {
                Text("列入免费开放名录的是「\(unit.name)」。预约、园区门票、特展与体验项目请分别向场馆核实。")
                    .lineSpacing(5)
                Link("市文物局免费名录 ↗", destination: unit.url).font(.headline)
                    .accessibilityIdentifier("destination.freeUnit")
            } else if let entry = place.entry {
                Text(entry.note).lineSpacing(5)
            }
            Text("核对 \(store.city.checked) · 出发前请确认当天开放和实际票价。")
                .font(.footnote).foregroundStyle(.secondary)
            Link("查看地点资料 ↗", destination: place.entry?.url ?? place.source).font(.headline)
                .accessibilityIdentifier("destination.source")
            NavigationLink("找有详细攻略的地方", value: Panel.directory(nil, detailed: true))
                .font(.subheadline.weight(.medium)).padding(.vertical, 5)
        }
        .padding(19).paperCard()
    }

    private func discoveryCard(_ clue: PlaceDiscovery) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("现场找一找", systemImage: "binoculars.fill")
                .font(.subheadline.bold()).foregroundStyle(Color.ink)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(Color.sun, in: Capsule())
            Text(clue.question).font(.headline).lineSpacing(4)
                .accessibilityIdentifier("destination.question")
            Button { revealed.toggle() } label: {
                HStack {
                    Text(revealed ? "收起答案" : "看看答案").font(.subheadline.bold())
                    Spacer()
                    Image(systemName: revealed ? "chevron.up" : "chevron.down")
                        .font(.caption.bold())
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("destination.reveal")
            if revealed {
                Divider()
                Text(clue.answer).lineSpacing(5)
                    .accessibilityIdentifier("destination.answer")
                Link("看看出处 ↗", destination: clue.url)
                    .font(.subheadline.bold()).frame(minHeight: 44)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 19).padding(.top, 18).padding(.bottom, 9)
        .paperCard()
    }

    private var arrivalCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(place.arrival == nil ? "地址参考" : "怎么去", systemImage: "mappin.and.ellipse")
                .font(.headline)
            if let address = place.address {
                Text(address).textSelection(.enabled)
                    .accessibilityIdentifier("destination.address")
            }
            if let info = place.arrival {
                Text(info.way).lineSpacing(5)
                if let gate = info.gate, let url = place.entranceURL {
                    Link(destination: url) {
                        Label("地图查找 · \(gate)", systemImage: "map")
                            .font(.subheadline.bold()).frame(maxWidth: .infinity, minHeight: 46)
                            .background(Color.canvas, in: Capsule())
                    }
                    .accessibilityIdentifier("destination.gate")
                }
                Divider()
                adviceBlock("到访时间", text: info.hours)
                Text("时间供安排参考。节假日、活动和临时调整请核对当日公告。")
                    .font(.footnote).foregroundStyle(.secondary)
                Link("查看出行资料 ↗", destination: info.url)
                    .font(.subheadline.bold())
                    .accessibilityIdentifier("destination.arrival")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(19).paperCard()
    }

    private var references: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let listing = place.listing {
                Link("\(listing.grade) 评级依据 · \(listing.name) ↗", destination: listing.url ?? store.city.sources.grades)
                    .accessibilityIdentifier("destination.grade")
            }
            if place.ticket?.url != nil || place.entry?.url != nil {
                Link("查看地点出处 ↗", destination: place.source)
            }
            if place.ticket != nil, let unit = place.freeUnit {
                Link("市文物局免费名录 ↗", destination: unit.url)
            }
            if let source = place.museum {
                Link("市文物局场馆资料 ↗", destination: source)
            }
            Text("地图按名称搜索，先核对门区再出发。打开地图和外部网页需联网。")
                .foregroundStyle(.secondary)
        }
        .font(.footnote)
    }
}

struct DayChooser: View {
    let title: String
    let ids: [String]
    @Environment(TravelStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let available = ids.filter { store.trip.day(of: $0) == nil }
        NavigationStack {
            List {
                Section {
                    ForEach(CityTrip.range, id: \.self) { day in
                        Button {
                            store.updateTrip { trip in trip.append(available, to: day) }
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("第 \(day) 天").font(.headline)
                                    if let date = store.trip.date(day) {
                                        Text(CityTrip.label(date)).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Text("已有 \(store.trip.days[day]?.count ?? 0) 站").font(.subheadline)
                                Image(systemName: "plus.circle.fill").foregroundStyle(Color.ink, Color.sun)
                                    .font(.title2)
                            }
                            .frame(minHeight: 44)
                        }
                        .disabled(available.isEmpty)
                        .accessibilityIdentifier("add.day.\(day)")
                    }
                } header: {
                    Text(title).font(.headline).textCase(nil)
                } footer: {
                    Text("添加 \(available.count) 个地点。已在行程里的地点保留原日期，不会重复添加。")
                }
            }
            .navigationTitle("加入哪一天？")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
            }
        }
        .presentationDetents([.large])
    }
}
