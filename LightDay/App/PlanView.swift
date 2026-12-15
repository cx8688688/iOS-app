import SwiftUI

struct PlanView: View {
    @EnvironmentObject private var model: LightDayModel
    @State private var pause = false
    @State private var guide = false

    var body: some View {
        let today = model.today
        if let schedule = model.diary.schedule(today), let plan = schedule.plan {
            let latest = model.diary.latest(through: today)
            let current = latest.flatMap { $0.day >= schedule.start ? $0.kg : nil } ?? plan.startingKg
            let progress = (plan.startingKg - current) / (plan.startingKg - plan.goalKg)
            let state = model.diary.planState(today)
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Label("阶段目标", systemImage: "flag.fill").font(.subheadline.bold())
                    Spacer()
                    Text(state == .active ? "第 \(schedule.start.distance(to: today) + 1) 天" : state.message)
                        .font(.caption.bold())
                }
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(plan.goalKg.oneDecimal).font(.system(size: 46, weight: .bold, design: .rounded))
                    Text("kg").font(.headline)
                    Spacer()
                    Text(state == .reached ? "本周期已达成" : "还有 \((current - plan.goalKg).oneDecimal) kg")
                        .font(.subheadline.bold())
                }
                Meter(ratio: progress, height: 11)
                HStack {
                    Text("起点 \(plan.startingKg.oneDecimal) kg")
                    Spacer()
                    Text("最近 \(current.oneDecimal) kg")
                }
                .font(.footnote.weight(.medium))
            }
            .foregroundStyle(Palette.ink).padding(22)
            .background(LinearGradient(colors: [Color(red: 1, green: 0.95, blue: 0.72), Palette.sun],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 28, style: .continuous))

            VStack(alignment: .leading, spacing: 13) {
                LabeledContent("计划周期", value: "\(plan.weeks) 周")
                LabeledContent("复盘日期", value: schedule.reviewDay.fullLabel)
                LabeledContent("日常活动", value: plan.activity.rawValue)
                if let ref = model.diary.reference(today) {
                    Divider()
                    LabeledContent("基础参考", value: "\(String(ref.total)) 千卡 / 天").font(.headline)
                    Text("未加入苹果健康的额外活动。体重达到目标或周期结束后，将暂停显示热量缺口。")
                        .font(.footnote).foregroundStyle(.secondary)
                } else {
                    Text("热量缺口已暂停。可以继续记录，或根据最近的变化重新制定计划。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .font(.subheadline).card()

            if schedule.reviewDay > today && !plan.habits.isEmpty {
                HabitCard(day: today)
                if plan.habits.contains(.walk) {
                    VStack(alignment: .leading, spacing: 14) {
                        Label("每周散步安排", systemImage: "figure.walk").font(.headline)
                        WeekPlan(days: .constant(plan.walkingDays), readOnly: true)
                    }
                    .card()
                }
            }

            Button("调整计划") { model.editor = .plan }.buttonStyle(SunnyButton())
            Button("结束计划，保留日记", role: .destructive) { pause = true }
                .frame(maxWidth: .infinity, minHeight: 44)
                .alert("从今天开始结束计划？", isPresented: $pause) {
                    Button("结束计划", role: .destructive) {
                        model.save(edit: { $0.setPlan(nil, on: today) })
                    }
                    Button("取消", role: .cancel) {}
                } message: {
                    Text("今天起不再显示目标和习惯安排。已记录的饮食、体重、饮水和打卡会保留。")
                }
        } else {
            VStack(alignment: .leading, spacing: 16) {
                Image("Bowl").resizable().scaledToFit().frame(height: 158)
                    .shadow(color: .black.opacity(0.14), radius: 12, y: 9)
                    .frame(maxWidth: .infinity).accessibilityHidden(true)
                Text("先定一个小目标").font(.title.bold())
                Text("选一个想达到的体重，给自己几周时间。Poise 会估算每日参考热量，也能帮你记住想坚持的小事。")
                    .foregroundStyle(.secondary)
                Button("制定减重计划") { model.editor = .plan }
                    .buttonStyle(SunnyButton()).accessibilityIdentifier("plan.create")
                Text("仅在本机计算。也可跳过计划，直接记录体重和饮食。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .card(22)
        }
        Button { model.editor = .menu } label: {
            HStack(spacing: 12) {
                Image(systemName: "calendar.badge.plus").font(.title2).foregroundStyle(Palette.mint)
                VStack(alignment: .leading, spacing: 4) {
                    Text("每周餐单").font(.headline)
                    Text("提前安排常吃的一餐，当天核对后再记入。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .card()
        }
        .buttonStyle(.plain)
        Button { guide = true } label: {
            Label("计算依据与适用范围", systemImage: "info.circle")
                .font(.subheadline).frame(maxWidth: .infinity, minHeight: 44)
        }
        .sheet(isPresented: $guide) {
            NavigationStack { CalculationGuide().toolbar { SheetHeader() } }
        }
    }
}

struct HabitCard: View {
    @EnvironmentObject private var model: LightDayModel
    let day: Day

    var body: some View {
        let habits = model.diary.habits(day)
        let completed = habits.filter { model.diary.checks.contains(HabitCheck(day: day, habit: $0)) }
        if !habits.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(day == model.today ? "今天的小事" : "\(day.label)的小事").font(.headline)
                    Spacer()
                    Text("\(completed.count) / \(habits.count)").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }
                ForEach(habits) { habit in
                    let checked = completed.contains(habit)
                    Button {
                        model.toggle(habit, day: day)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: habit.symbol).frame(width: 22)
                            Text(habit.rawValue).strikethrough(checked)
                            Spacer()
                            Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                .font(.title3).foregroundStyle(checked ? Palette.mint : Color.secondary)
                        }
                        .contentShape(Rectangle()).frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityValue(checked ? "已完成" : "未完成")
                }
            }
            .card()
            .sensoryFeedback(.selection, trigger: completed.count)
        }
    }
}

struct WeekPlan: View {
    @Binding var days: Set<Int>
    var readOnly = false

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { index in
                let name = Day.weekdayNames[index]
                let selected = days.contains(index)
                Button {
                    if selected { days.remove(index) }
                    else { days.insert(index) }
                } label: {
                    Text(name).font(.subheadline.bold()).minimumScaleFactor(0.65)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(selected ? Palette.ink : Color.primary)
                        .background(selected ? Palette.sun : Color.clear, in: Circle())
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .allowsHitTesting(!readOnly)
                .accessibilityLabel("周\(name)")
                .accessibilityValue(selected ? "已安排散步" : "未安排")
                .accessibilityRemoveTraits(readOnly ? .isButton : [])
            }
        }
    }
}
