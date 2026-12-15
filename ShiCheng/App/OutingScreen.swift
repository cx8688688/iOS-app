import SwiftUI

struct OutingScreen: View {
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router
    @State private var budget = 60
    @State private var reserved = false
    @State private var preferFinish = false
    @State private var selected: String?
    @State private var restored = false

    private var buffer: Int { reserved ? 15 : 0 }

    var body: some View {
        let trail = store.guide.trail(selected) ?? store.trail
        let journey = store.passport[trail]
        let plan = Outing.suggest(in: trail, journey: journey, budget: budget, buffer: buffer,
                                  preferFinish: preferFinish)
        Screen {
            VStack(alignment: .leading, spacing: 12) {
                Text("还有多少时间？").font(.headline)
                HStack(spacing: 10) {
                    Button {
                        budget -= 5
                    } label: { RoundIcon(symbol: "minus") }
                    .disabled(budget <= 15)
                    .accessibilityLabel("减少五分钟")
                    .accessibilityIdentifier("time.minus")
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(budget)").font(.system(size: 52, weight: .bold)).monospacedDigit()
                        Text("分钟").foregroundStyle(.secondary).font(.subheadline)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("time.budget")
                    Button {
                        budget += 5
                    } label: { RoundIcon(symbol: "plus") }
                    .disabled(budget >= 240)
                    .accessibilityLabel("增加五分钟")
                    .accessibilityIdentifier("time.plus")
                }
                HStack(spacing: 6) {
                    ForEach([30, 60, 90, 120], id: \.self) { value in
                        Button {
                            budget = value
                        } label: {
                            Text("\(value)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(value == budget ? Color.ink : Color.primary)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(value == budget ? Color.sun : Color.canvas, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(value) 分钟")
                        .accessibilityAddTraits(value == budget ? .isSelected : [])
                        .accessibilityIdentifier("time.\(value)")
                    }
                }
                Toggle("预留 15 分钟排队或休息", isOn: $reserved)
                    .font(.subheadline)
                    .frame(minHeight: 44)
                    .tint(.green)
                    .accessibilityIdentifier("time.buffer")
                Picker("时间有限时", selection: $preferFinish) {
                    Text("从当前站走").tag(false)
                    Text("保留终点").tag(true)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("time.priority")
            }
            .padding(18)
            .paperCard()
            Text("挑一段顺路的").font(.title3.bold())
            VStack(spacing: 9) {
                ForEach(store.guide.routes(in: store.trail.cityID)) { route in
                    let log = store.passport[route]
                    let option = Outing.suggest(in: route, journey: log, budget: budget, buffer: buffer,
                                                preferFinish: preferFinish)
                    let active = route.id == trail.id
                    Button {
                        selected = route.id
                    } label: {
                        HStack(spacing: 12) {
                            Photo(route.cover)
                                .frame(width: 53, height: 60)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                            VStack(alignment: .leading, spacing: 5) {
                                Text(route.title).font(.headline)
                                Text(summary(route, log, option)).font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: active ? "checkmark.circle.fill" : "circle")
                                .font(.title2)
                                .foregroundStyle(active ? Color.primary : Color.secondary)
                        }
                        .multilineTextAlignment(.leading)
                        .padding(12)
                        .paperCard(20)
                        .overlay {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(active ? Color.sun : .clear, lineWidth: 2)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(active ? .isSelected : [])
                    .accessibilityIdentifier("time.route." + route.theme.rawValue)
                }
            }
            if let plan {
                let minutes = plan.minutes(in: trail)
                let later = trail.stops.filter { journey.visits[$0.id] == nil && !plan.stopIDs.contains($0.id) }
                VStack(alignment: .leading, spacing: 12) {
                    Text(plan.stops(in: trail).map(\.shortName).joined(separator: " → "))
                        .font(.headline)
                    Text("\(plan.pace.title) · 预计 \(minutes) 分钟，余 \(budget - minutes) 分钟" +
                         (reserved ? "（含预留的 15 分钟）" : ""))
                    if !later.isEmpty {
                        Text("下次再去 · " + later.map(\.shortName).joined(separator: "、"))
                    }
                    Text("不含去起点的路程。")
                        .foregroundStyle(.secondary)
                    if let prior = store.journey.activeOuting(in: store.trail),
                       prior.budgetLeft(in: store.trail, journey: store.journey) < prior.budget {
                        Text("已扣除打卡站的建议用时，请按实际余量调整。")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.subheadline)
                .lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .paperCard()
                .accessibilityIdentifier("time.summary")
            } else {
                Text(journey.isComplete(trail) ? "这条线已经走完，换一条试试。" : "时间不够，可以多留几分钟，或换一条路线。")
                    .foregroundStyle(.secondary)
                    .font(.subheadline)
            }
        }
        .navigationTitle("按时间排")
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                guard let plan else { return }
                store.start(plan)
                router.show(.walk)
            } label: {
                if let plan {
                    Text("按这 \(plan.stopIDs.count) 站出发 · 约 \(plan.minutes(in: trail)) 分钟")
                } else {
                    Text("暂时没有合适的行程")
                }
            }
            .buttonStyle(SunButtonStyle())
            .disabled(plan == nil)
            .accessibilityIdentifier("time.apply")
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .background(Color.canvas)
        }
        .onAppear {
            guard !restored else { return }
            restored = true
            if let active = store.journey.activeOuting(in: store.trail) {
                budget = active.budgetLeft(in: store.trail, journey: store.journey)
                reserved = active.buffer > 0
                preferFinish = active.preferFinish == true
            }
        }
    }

    private func summary(_ route: Trail, _ journey: Journey, _ option: Outing?) -> String {
        if journey.isComplete(route) { return "已走完" }
        guard let option, let start = option.stops(in: route).first else { return "时间不够，换一条试试" }
        let end = option.stops(in: route).last?.shortName ?? start.shortName
        let segment = option.stopIDs.count == 1 ? start.shortName : "\(start.shortName) → \(end)"
        return "\(segment) · \(option.stopIDs.count) 站 · 约 \(option.minutes(in: route)) 分钟"
    }
}
