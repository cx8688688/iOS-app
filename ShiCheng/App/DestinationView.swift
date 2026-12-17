import SwiftUI
import UIKit

struct DestinationView: View {
    let place: Destination
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router
    @Environment(\.openURL) private var openURL
    @State private var choosing = false
    @State private var mapError = false
    @State private var copied = false

    var body: some View {
        Screen {
            if let image = place.image {
                Photo(image).frame(height: 185)
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .overlay(alignment: .bottomTrailing) {
                        Text("示意图").font(.caption2).foregroundStyle(.white)
                            .padding(.vertical, 4).padding(.horizontal, 8)
                            .background(.black.opacity(0.4), in: Capsule()).padding(12)
                    }
            }
            HStack(spacing: 12) {
                if place.image == nil { PlaceArtwork(place: place, size: 60) }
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
            Text(place.idea).lineSpacing(5).frame(maxWidth: .infinity, alignment: .leading)
            utility
            if let advice = place.ticket {
                guidance(advice)
                suggestions(advice)
            } else {
                basic
            }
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
        .navigationTitle(place.ticket == nil ? "北京名录" : "游玩攻略")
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
            Divider()
            let heading = place.kind == "京味美食" ? "怎么点" : advice.reserved ? "怎么预约" : advice.free ? "怎么逛" : "怎么买票"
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
            Label("名录收录 · 入场待核实", systemImage: "book.pages").font(.headline)
            Text("先看下方资料，再向场馆或景区核对当天是否开放、是否接待个人、预约要求和实际入口。这里的停留时间是游玩建议。")
                .lineSpacing(5)
            Link("查看地点资料 ↗", destination: place.source).font(.headline)
                .accessibilityIdentifier("destination.source")
            NavigationLink("找有详细攻略的地方", value: Panel.directory(nil, detailed: true))
                .font(.subheadline.weight(.medium)).padding(.vertical, 5)
        }
        .padding(19).paperCard()
    }

    private var references: some View {
        VStack(alignment: .leading, spacing: 12) {
            if place.ticket?.url != nil {
                Link("查看地点出处 ↗", destination: place.source)
            }
            if let source = place.museum {
                Link("市文物局场馆资料 ↗", destination: source)
            }
            Text("地图按区和地名搜索，请核实入口。打开地图和外部网页需联网。")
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
