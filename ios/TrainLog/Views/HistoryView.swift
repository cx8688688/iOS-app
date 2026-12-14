import SwiftData
import SwiftUI

struct HistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(
        filter: #Predicate<WorkoutSession> { $0.statusRaw == "completed" },
        sort: \WorkoutSession.startedAt,
        order: .reverse
    ) private var sessions: [WorkoutSession]

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                if sessions.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.largeTitle)
                            .foregroundStyle(AppTheme.textTertiary)
                        Text("暂无历史记录")
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("完成一次训练后，这里将展示正式容量与逐组明细。")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(sessions) { session in
                                NavigationLink {
                                    SessionDetailView(session: session)
                                } label: {
                                    historyCard(session)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("训练历史")
        }
    }

    private func historyCard(_ session: WorkoutSession) -> some View {
        let stats = WorkoutEngine.calculateStats(for: session)
        let end = session.endedAt ?? session.startedAt

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(session.title)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            HStack(spacing: 14) {
                Label(Formatters.duration(from: session.startedAt, to: end), systemImage: "timer")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(AppTheme.textSecondary)

                Text("正式 \(stats.completedWorkingSets) 组")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(AppTheme.workingBlue)

                if stats.completedWarmupSets > 0 {
                    Text("热身 \(stats.completedWarmupSets) 组")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(AppTheme.warmupAmber)
                }

                Spacer()

                Text(Formatters.volume(stats.workingVolumeKg))
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(AppTheme.primaryAccent)
            }
        }
        .glassCard()
    }
}

struct SessionDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Bindable var session: WorkoutSession

    @State private var showDeleteAlert = false
    @State private var saveError: String?

    var body: some View {
        let stats = WorkoutEngine.calculateStats(for: session)
        let end = session.endedAt ?? session.startedAt

        ZStack {
            AppTheme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(session.startedAt.formatted(date: .long, time: .shortened))
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                            Spacer()
                            Text("用时 \(Formatters.duration(from: session.startedAt, to: end))")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(AppTheme.textSecondary)
                        }

                        HStack {
                            statColumn("正式容量", Formatters.volume(stats.workingVolumeKg), AppTheme.primaryAccent)
                            statColumn("正式组数", "\(stats.completedWorkingSets)", AppTheme.workingBlue)
                            statColumn("热身组数", "\(stats.completedWarmupSets)", AppTheme.warmupAmber)
                        }

                        if !session.notes.isEmpty {
                            Text(session.notes)
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textSecondary)
                                .padding(.top, 4)
                        }
                    }
                    .glassCard()

                    ForEach(session.sortedExercises) { exercise in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(exercise.name)
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)

                            ForEach(exercise.sortedSets) { set in
                                EditableHistorySetRow(set: set, onChange: saveEdit)
                            }
                        }
                        .glassCard()
                    }
                }
                .padding()
            }
        }
        .navigationTitle(session.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .destructive) {
                    showDeleteAlert = true
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(AppTheme.failureRed)
                }
            }
        }
        .alert("训练记录未保存", isPresented: Binding(
            get: { saveError != nil }, set: { if !$0 { saveError = nil } }
        )) { Button("好", role: .cancel) {} } message: { Text(saveError ?? "") }
        .alert("确认删除这条训练记录？", isPresented: $showDeleteAlert) {
            Button("删除", role: .destructive) {
                do {
                    try RecordStore.commit(in: modelContext) { modelContext.delete(session) }
                    dismiss()
                } catch {
                    saveError = error.localizedDescription
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("删除后无法恢复。")
        }
    }

    private func saveEdit() {
        guard modelContext.hasChanges else { return }
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            saveError = "修改未保存，已恢复上次记录。\n\(error.localizedDescription)"
        }
    }

    private func statColumn(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
            Text(value)
                .font(.headline.monospacedDigit())
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct EditableHistorySetRow: View {
    @Bindable var set: SetEntry
    let onChange: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            SetTypeBadgeButton(type: set.type) {
                set.type = set.type.next()
                onChange()
            }

            OptionalWeightField(weight: $set.weightKg)
                .onChange(of: set.weightKg) { _, _ in onChange() }
            OptionalRepsField(reps: $set.reps)
                .onChange(of: set.reps) { _, _ in onChange() }

            Text(set.isCompleted ? "已完成" : "未完成")
                .font(.caption2)
                .foregroundStyle(set.isCompleted ? AppTheme.primaryAccent : AppTheme.textTertiary)
                .frame(width: 44, alignment: .trailing)
        }
    }
}
