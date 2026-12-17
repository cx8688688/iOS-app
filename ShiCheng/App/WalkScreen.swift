import SwiftUI

struct WalkScreen: View {
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var size
    @State private var lastCheckIn: ContinuousClock.Instant?
    @State private var finishedOuting = false

    private func stationGuide(stop: Stop, trail: Trail, journey: Journey) -> some View {
        let chosen = journey.taste(at: stop) ?? stop.site
        let index = (trail.stops.firstIndex { $0.id == stop.id } ?? 0) + 1
        return Screen {
            PageTitle("漫游") {
                if stop.frames != nil {
                    let selected = trail.stops.filter { journey.frame(at: $0) != nil }.count
                    Label("镜头 \(selected) / \(trail.stops.count)", systemImage: "camera")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .floatingPill()
                        .accessibilityIdentifier("walk.frames")
                } else if stop.question != nil {
                    Picker("漫游方式", selection: mode) {
                        ForEach(WalkMode.allCases, id: \.self) { choice in
                            Text(choice.title).tag(choice)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: size.isAccessibilitySize ? .infinity : 179)
                    .accessibilityIdentifier("walk.mode")
                } else {
                    Label(stop.shortName, systemImage: "fork.knife")
                        .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                }
            }
            Photo(chosen.image)
                .containerRelativeFrame(.vertical) { height, _ in
                    max(190, min(height * 0.45, 330))
                }
                .overlay {
                    LinearGradient(colors: [.clear, .black.opacity(0.62)], startPoint: .center, endPoint: .bottom)
                }
                .overlay(alignment: .top) {
                    HStack {
                        Button {
                            router.panel = .plan
                        } label: {
                            HStack(spacing: 5) {
                                if journey.visits[stop.id] != nil {
                                    Image(systemName: "checkmark.circle.fill")
                                }
                                Text(String(format: "%02d / %02d", index, trail.stops.count))
                                    .monospacedDigit()
                                Image(systemName: "chevron.down").font(.caption2.bold())
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 13)
                            .frame(minHeight: 36)
                            .background(.black.opacity(0.48), in: Capsule())
                            .frame(minHeight: 46)
                            .contentShape(Capsule())
                        }
                        .accessibilityLabel("选择站点，第 \(index) 站，共 \(trail.stops.count) 站")
                        .accessibilityIdentifier("walk.stops")
                        Spacer()
                        Bookmark(spot: chosen)
                    }
                    .padding(11)
                }
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(chosen.id == stop.id ? trail.title : "\(stop.shortName) · \(chosen.name)")
                            .font(.subheadline.weight(.medium))
                        Text(stop.site.name)
                            .font(.title.bold())
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("walk.current")
                    }
                    .foregroundStyle(.white)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .padding(20)
                }
                .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                .shadow(color: .black.opacity(0.08), radius: 10, y: 5)

            if journey.mode == .clues, let question = stop.question {
                ObservationCard(stop: stop, question: question)
            } else if !stop.tastes.isEmpty {
                SnackCard(stop: stop)
            } else {
                GuideCard(stop: stop)
            }

            if let outing = journey.activeOuting(in: trail) {
                Button {
                    router.panel = .schedule
                } label: {
                    HStack {
                        Image(systemName: "clock")
                        Text("本次剩 \(outing.stops(in: trail, excluding: journey).count) 站 · 约 \(outing.minutes(in: trail, excluding: journey)) 分钟")
                        Spacer()
                        Text("重排").fontWeight(.semibold)
                        Image(systemName: "chevron.right").font(.caption)
                    }
                    .font(.subheadline)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 50)
                    .paperCard(20)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("walk.reschedule")
            }

            HStack(alignment: .center, spacing: 10) {
                Button { router.panel = .map(stop.id) } label: {
                    Label("地图导航", systemImage: "location")
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("walk.map")
                Spacer()
                if journey.visits[stop.id] != nil {
                    Button("查看手记") { router.panel = .journal }
                        .frame(minHeight: 44)
                } else if let next = journey.next(in: trail, after: stop.id) {
                    Button("稍后再来") {
                        store.change { $0.select(next.id, in: $1) }
                    }
                    .frame(minHeight: 44)
                    .accessibilityHint("跳过本站，当前进度保持不变")
                    .accessibilityIdentifier("walk.defer")
                }
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.top, -8)
            Text("请在到访后手动打卡。线索可跳过，图片仅作示意。")
                .foregroundStyle(.secondary)
                .font(.footnote)
                .padding(.horizontal, 6)
                .padding(.top, -9)
        }
        .id(stop.id)
        .contentShape(Rectangle())
        .clipped()
    }

    var body: some View {
        let stop = store.stop
        let trail = store.trail
        let journey = store.journey
        VStack(spacing: 0) {
            stationGuide(stop: stop, trail: trail, journey: journey)
            HStack(spacing: 12) {
                Button { router.panel = .plan } label: { RoundIcon(symbol: "map", size: 54) }
                    .accessibilityLabel("路线与站点")
                    .accessibilityIdentifier("walk.plan")
                Button {
                    advance(from: stop)
                } label: {
                    HStack(spacing: 9) {
                        Text(buttonTitle(at: stop))
                        Image(systemName: journey.isComplete(trail) ? "book.closed" : "arrow.right")
                    }
                }
                .buttonStyle(SunButtonStyle())
                .accessibilityIdentifier("walk.checkIn")
                .accessibilityHint(journey.visits[stop.id] == nil ? "按实际到访手动记录，无需回答线索" : "保留原打卡记录")
            }
            .padding(.horizontal, 19)
            .padding(.vertical, 7)
            .frame(maxWidth: 610)
            .background(Color.canvas)
        }
        .sensoryFeedback(.success, trigger: journey.visits.count)
        .alert("这段行程走完了", isPresented: $finishedOuting) {
            Button("先收进护照") { router.show(.passport) }
            Button("继续走完整条线", role: .cancel) {}
        } message: {
            Text("已保留所有打卡。再到 \(trail.stops.count - journey.visited(in: trail).count) 站即可点亮「\(trail.badgeTitle)」。")
        }
    }

    private var mode: Binding<WalkMode> {
        Binding(get: { store.journey.mode }, set: { value in
            store.change { journey, _ in journey.mode = value }
        })
    }

    private func buttonTitle(at stop: Stop) -> String {
        let journey = store.journey
        let trail = store.trail
        if journey.isComplete(trail) { return "查看城市护照" }
        if let outing = journey.activeOuting(in: trail), outing.isLast(stop.id, in: trail, journey: journey),
           journey.visited(in: trail).count + 1 < trail.stops.count {
            return "打卡，结束这一段"
        }
        guard let next = journey.next(in: trail, after: stop.id) else { return "打卡，点亮徽章" }
        return journey.visits[stop.id] == nil ? "打卡，去\(next.shortName)" : "继续去\(next.shortName)"
    }

    private func advance(from stop: Stop) {
        let journey = store.journey
        guard store.stop.id == stop.id else { return }
        if journey.isComplete(store.trail) {
            router.show(.passport)
        } else if journey.visits[stop.id] != nil {
            if let next = journey.next(in: store.trail, after: stop.id) {
                store.change { $0.select(next.id, in: $1) }
            }
        } else {
            let now = ContinuousClock.now
            if let lastCheckIn, now - lastCheckIn < .milliseconds(500) { return }
            lastCheckIn = now
            store.change { journey, route in
                journey.checkIn(stop.id, in: route, at: Date())
            }
            if store.journey.isComplete(store.trail) {
                router.show(.passport)
            } else if let plan = journey.activeOuting(in: store.trail),
                      plan.isLast(stop.id, in: store.trail, journey: journey) {
                finishedOuting = true
            }
        }
    }
}

private struct GuideCard: View {
    let stop: Stop
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label(stop.frames == nil ? "随行导览" : "选一个镜头", systemImage: stop.frames == nil ? "book" : "camera")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if stop.question != nil {
                    Button("找线索") { store.change { journey, _ in journey.mode = .clues } }
                        .accessibilityIdentifier("walk.clues")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(minHeight: 44)
                }
            }
            Text(stop.site.caption)
                .font(.title3.weight(.semibold))
            if let frames = stop.frames {
                FrameChoices(stop: stop, frames: frames)
            } else {
                Text(stop.site.story)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if store.trail.theme == .photo && stop.frames == nil {
                Label(stop.photoTip, systemImage: "camera")
                    .font(.subheadline.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
            } else if store.trail.theme == .taste {
                Label("不用购买。配料以店家说明为准。", systemImage: "fork.knife")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Button {
                router.panel = .detail(stop.id)
            } label: {
                HStack {
                    Image(systemName: "figure.walk")
                    Text(stop.frames == nil ? "到达方式与备选" : "地点故事与走法")
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption)
                }
                .font(.subheadline.weight(.medium))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
        }
        .padding(.horizontal, 19)
        .padding(.vertical, 11)
        .paperCard()
    }
}

private struct FrameChoices: View {
    let stop: Stop
    let frames: [Question.Option]
    @Environment(TravelStore.self) private var store
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let choice = store.journey.frame(at: stop)
        Text(stop.photoTip)
            .font(.subheadline).foregroundStyle(.secondary)
            .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        let layout = size >= .xxLarge ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            ForEach(frames) { frame in
                let selected = choice?.id == frame.id
                Button {
                    store.change { $0.respond(selected ? nil : .choice(frame.id), at: stop.id, in: $1) }
                } label: {
                    HStack(spacing: 5) {
                        if selected { Image(systemName: "checkmark") }
                        Text(frame.label).fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .foregroundStyle(selected ? Color.ink : Color.primary)
                    .background(selected ? Color.sun : Color.canvas, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("frame." + frame.id)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        Text(choice == nil ? "选中的文字会印在纪念票上，无需拍照。" : "已选「\(choice?.label ?? "")」，再点一次取消。")
            .font(.footnote).foregroundStyle(.secondary)
            .sensoryFeedback(.selection, trigger: choice?.id)
    }
}

private struct ObservationCard: View {
    let stop: Stop
    let question: Question
    @Environment(TravelStore.self) private var store
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let response = store.journey.responses[stop.id]
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Image(systemName: "sparkles").foregroundStyle(.orange)
                Text("观察线索").font(.subheadline.weight(.semibold))
                Spacer()
                Button("看导览") { store.change { journey, _ in journey.mode = .stroll } }
                    .frame(minHeight: 44)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Text(question.prompt)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            let layout = size.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 8))
                : AnyLayout(HStackLayout(spacing: 8))
            layout {
                ForEach(question.options) { option in
                    let selected = response?.value == option.id || (response == .revealed && option.id == question.answer)
                    Button {
                        respond(.choice(option.id))
                    } label: {
                        Text(option.label)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(selected ? Color.paper : .primary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(selected ? Color.primary : Color.canvas, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("clue." + option.id)
                }
            }
            if response == .revealed || response?.value == question.answer {
                Text((response == .revealed ? "答案是\(question.answerLabel)。" : "猜对了！") + question.explanation)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 10)
                    .accessibilityIdentifier("clue.answer")
            } else if response == .skipped {
                Button("已跳过，再看看") { respond(nil) }
                    .frame(minHeight: 44)
                    .font(.subheadline)
            } else {
                if response != nil {
                    Text("再观察一下，也可以直接看答案。")
                        .foregroundStyle(.secondary)
                        .font(.footnote)
                        .accessibilityIdentifier("clue.retry")
                }
                HStack {
                    Button("揭晓答案") { respond(.revealed) }
                        .accessibilityIdentifier("clue.reveal")
                        .frame(minHeight: 44)
                    Spacer()
                    Button("跳过线索") { respond(.skipped) }
                        .accessibilityIdentifier("clue.skip")
                        .frame(minHeight: 44)
                }
                .foregroundStyle(.secondary)
                .font(.subheadline)
            }
        }
        .padding(.horizontal, 19)
        .padding(.vertical, 11)
        .paperCard()
    }

    private func respond(_ answer: Response?) {
        store.change { $0.respond(answer, at: stop.id, in: $1) }
    }
}

private struct SnackCard: View {
    let stop: Stop
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let choice = store.journey.taste(at: stop)
        VStack(alignment: .leading, spacing: 13) {
            Text("这一路，想尝哪一口？").font(.headline)
            let layout = size.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 8))
                : AnyLayout(HStackLayout(spacing: 8))
            layout {
                ForEach(stop.tastes) { food in
                    let chosen = choice?.id == food.id
                    Button {
                        store.change { $0.respond(.choice(food.id), at: stop.id, in: $1) }
                    } label: {
                        HStack(spacing: 7) {
                            Photo(food.image).frame(width: 32, height: 32).clipShape(Circle())
                            Text(food.name).font(.footnote.weight(.semibold)).minimumScaleFactor(0.8)
                        }
                        .padding(.horizontal, 7)
                        .frame(maxWidth: .infinity, minHeight: 47)
                        .foregroundStyle(chosen ? Color.paper : .primary)
                        .background(chosen ? Color.primary : Color.canvas, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                    .accessibilityIdentifier("taste." + food.id)
                }
            }
            Text(choice?.caption ?? "只记下想尝的味道，不用购买。也可以沿街逛逛，直接去下一站。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
            HStack {
                Button(choice == nil ? stop.shortName + "导览" : "了解这道小吃") {
                    router.panel = .detail(choice?.id ?? stop.id)
                }
                .frame(minHeight: 44)
                Spacer()
                if choice != nil {
                    Button("取消选择") {
                        store.change { $0.respond(nil, at: stop.id, in: $1) }
                    }
                    .frame(minHeight: 44)
                }
            }
            .font(.subheadline)
        }
        .padding(.horizontal, 19)
        .padding(.top, 20)
        .padding(.bottom, 6)
        .paperCard()
    }
}
