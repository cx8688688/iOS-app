import SwiftData
import SwiftUI

struct MindSheet: View {
    @EnvironmentObject private var store: WellbeingStore
    @EnvironmentObject private var health: HealthKitService
    @Environment(\.recordDay) private var recordDay
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query(filter: #Predicate<WorkoutSession> { $0.statusRaw == "completed" })
    private var sessions: [WorkoutSession]
    @State private var date: Date?
    @State private var answers: [Feeling: Int] = [:]
    @State private var days = 7
    @State private var feeling = Feeling.mood
    @State private var sleep: [Date: Double] = [:]
    @State private var confirmDelete = false
    @State private var failed = false
    @State private var saved: LocalDay?
    @State private var showHistory = false

    private var day: LocalDay { LocalDay(date ?? recordDay) }
    private var existing: CheckIn? { store.journal.checkIns.first { $0.day == day } }
    private var pending: CheckIn? {
        guard let mood = answer(.mood), let stress = answer(.stress), let energy = answer(.energy) else { return nil }
        return CheckIn(day: day, mood: mood, stress: stress, energy: energy)
    }

    private func answer(_ item: Feeling) -> Int? {
        answers[item] ?? existing?.value(for: item)
    }

    private var trend: FeelingTrend {
        FeelingTrend(
            ending: recordDay, count: days, records: store.journal.checkIns, sleep: sleep,
            workouts: sessions.map(\.startedAt)
        )
    }

    private struct SleepRequest: Equatable {
        let day: Date
        let refresh: Date?
        let count: Int
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background
                ScrollView {
                    VStack(spacing: 14) {
                        editor
                        MindTrendCard(trend: trend, feeling: $feeling, days: $days)
                        if !store.journal.checkIns.isEmpty {
                            Button {
                                showHistory = true
                            } label: {
                                HStack {
                                    Label("全部自评（\(store.journal.checkIns.count)）", systemImage: "calendar")
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                }
                                .glassCard()
                            }
                            .disabled(!answers.isEmpty || store.busy)
                        }
                        Text("自评只记录个人感受，不能用于心理诊断。记录保存在本机，不发给 AI。已请求系统排除备份，换机或卸载后可能无法恢复。")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .padding()
                }
                .id(day)
            }
            .navigationTitle("心理状态")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(DraftDismissal(hasUnsavedInput: !answers.isEmpty, isSaving: store.busy))
            .sheet(isPresented: $showHistory) { history }
            .alert("删除这天的自评？", isPresented: $confirmDelete) {
                Button("取消", role: .cancel) {}
                Button("删除", role: .destructive) { save(nil) }
            } message: { Text("\(day.label)的心情、压力和精力记录将一起删除。") }
            .alert("未能更新自评", isPresented: $failed) {
                Button("好", role: .cancel) {}
            } message: { Text("输入已保留。请解锁设备并检查剩余空间后重试。") }
            .task(id: SleepRequest(day: recordDay, refresh: health.lastRefresh, count: days)) {
                sleep = [:]
                let values = await health.sleepHistory(through: Date(), count: days)
                if !Task.isCancelled { sleep = values }
            }
        }
        .tint(WellbeingStyle.violet)
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(Calendar.current.isDateInToday(date ?? recordDay) ? "今天感觉如何？" : "这天感觉如何？")
                    .font(.headline)
                Spacer(minLength: 2)
                DatePicker("选择自评日期", selection: Binding(
                    get: { date ?? recordDay },
                    set: { date = Calendar.current.startOfDay(for: $0); saved = nil }
                ), in: ...Date(), displayedComponents: .date)
                .labelsHidden()
                .disabled(!answers.isEmpty)
            }
            ForEach(Feeling.allCases) { item in
                question(item)
            }
            Button {
                if let pending { save(pending) }
            } label: {
                Text(saveLabel)
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.borderedProminent)
            .disabled(pending == nil || answers.isEmpty || store.busy)
            .accessibilityIdentifier("mind.save")
            if existing != nil && answers.isEmpty {
                HStack {
                    Label(saved == day ? "已保存在本机" : "已记录，可直接修改", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(WellbeingStyle.violet)
                    Spacer()
                    Button("删除", role: .destructive) { confirmDelete = true }
                        .accessibilityIdentifier("mind.delete")
                }
                .font(.footnote)
            }
        }
        .disabled(store.busy)
        .glassCard()
    }

    private var saveLabel: String {
        if store.busy { return "正在保存…" }
        if pending == nil { return "已选 \(answers.count) / 3 项" }
        if existing == nil { return "保存自评" }
        return answers.isEmpty ? "已记录" : "保存修改"
    }

    private func question(_ item: Feeling) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(item.rawValue).font(.subheadline.bold())
                Spacer()
                if let score = answer(item) {
                    Text("\(score) / 5").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            let columns = typeSize >= .xxLarge ? 3 : 5
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 4), count: columns), spacing: 5) {
                ForEach(1...5, id: \.self) { score in
                    let selected = answer(item) == score
                    let name = item.choices[score - 1]
                    Button {
                        date = date ?? recordDay
                        saved = nil
                        answers[item] = existing?.value(for: item) == score ? nil : score
                    } label: {
                        Text(name).font(.caption.weight(.semibold))
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(selected ? Color.white : AppTheme.textPrimary)
                            .background(selected ? WellbeingStyle.violet : AppTheme.elevatedSurface,
                                        in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(item.rawValue)，\(name)，\(score) 分")
                    .accessibilityIdentifier("mind.\(item.rawValue).\(score)")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    private var history: some View {
        NavigationStack {
            List(store.journal.checkIns) { entry in
                Button {
                    date = entry.day.date.map { Calendar.current.startOfDay(for: $0) }
                    saved = nil
                    showHistory = false
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.day.label).font(.headline)
                        Text("心情 \(entry.mood) · 压力 \(entry.stress) · 精力 \(entry.energy)")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .accessibilityHint("返回此日查看或修改自评")
            }
            .navigationTitle("全部自评")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("完成") { showHistory = false } }
            }
        }
    }

    private func save(_ entry: CheckIn?) {
        let target = day
        Task {
            do {
                try await store.update {
                    if let entry { $0.put(entry) } else { $0.removeCheckIn(on: target) }
                }
                answers = [:]
                saved = entry?.day
            } catch { failed = true }
        }
    }
}
