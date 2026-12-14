import SwiftData
import SwiftUI

struct ActiveWorkoutView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var audioCueService: AudioCueService
    @EnvironmentObject private var restTimer: RestTimerManager
    @EnvironmentObject private var watchSync: WatchSyncManager

    @Bindable var session: WorkoutSession
    let onClose: () -> Void

    @Query private var allTemplates: [WorkoutTemplate]

    @State private var showAddExerciseAlert = false
    @State private var newExerciseName = ""
    @State private var showFinishSheet = false
    @State private var showAudioSettings = false
    @State private var saveError: String?

    private var linkedTemplate: WorkoutTemplate? {
        guard let tid = session.templateId else { return nil }
        return allTemplates.first { $0.id == tid }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        liveSummaryStrip

                        ForEach(session.sortedExercises) { exercise in
                            ActiveExerciseCard(
                                exercise: exercise,
                                onChange: { saveProgress() },
                                onSetCompleted: { seconds in saveProgress(restSeconds: seconds) },
                                onDeleteExercise: {
                                    deleteExercise(exercise)
                                }
                            )
                        }

                        Button {
                            newExerciseName = ""
                            showAddExerciseAlert = true
                        } label: {
                            Label("临时添加动作", systemImage: "plus.circle.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(AppTheme.elevatedSurface)
                                .foregroundStyle(AppTheme.primaryAccent)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(AppTheme.primaryAccent.opacity(0.35), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)

                        Spacer().frame(height: restTimer.isRunning ? 110 : 24)
                    }
                    .padding()
                }

                if restTimer.isRunning {
                    floatingRestTimerBar
                        .padding(.horizontal)
                        .padding(.bottom, 12)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.85), value: restTimer.isRunning)
            .navigationTitle(session.title)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                watchSync.syncActiveSession(session, restEndDate: restTimer.endDateSnapshot)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("收起") {
                        if saveProgress() { onClose() }
                    }
                    .foregroundStyle(AppTheme.textSecondary)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 14) {
                        Button {
                            showAudioSettings = true
                        } label: {
                            Image(systemName: "airpodspro")
                                .foregroundStyle(audioCueService.mode == .off ? AppTheme.textTertiary : AppTheme.primaryAccent)
                        }

                        Button("结束") {
                            if saveProgress() { showFinishSheet = true }
                        }
                        .fontWeight(.bold)
                        .foregroundStyle(AppTheme.primaryAccent)
                    }
                }
            }
            .alert("临时添加动作", isPresented: $showAddExerciseAlert) {
                TextField("动作名称，如：龙门架夹胸", text: $newExerciseName)
                Button("添加") {
                    let trimmed = newExerciseName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    let entry = ExerciseEntry(
                        order: session.exercises.count,
                        name: trimmed,
                        defaultRestSeconds: 90
                    )
                    _ = WorkoutEngine.addSet(to: entry)
                    session.exercises.append(entry)
                    saveProgress()
                }
                Button("取消", role: .cancel) {}
            }
            .alert("训练进度未保存", isPresented: Binding(
                get: { saveError != nil }, set: { if !$0 { saveError = nil } }
            )) {
                Button("重试") { saveProgress() }
                Button("继续编辑", role: .cancel) {}
            } message: { Text(saveError ?? "") }
            .sheet(isPresented: $showAudioSettings) {
                AudioSettingsSheet()
            }
            .sheet(isPresented: $showFinishSheet) {
                FinishWorkoutSheet(
                    session: session,
                    linkedTemplate: linkedTemplate,
                    onConfirmedFinish: {
                        restTimer.skip()
                        watchSync.endSession(session.id)
                        onClose()
                    }
                )
            }
        }
    }

    private var liveSummaryStrip: some View {
        let stats = WorkoutEngine.calculateStats(for: session)
        return TimelineView(.periodic(from: .now, by: 1)) { context in
            HStack(spacing: 0) {
                metricBlock(title: "用时", value: Formatters.duration(from: session.startedAt, to: context.date), color: AppTheme.textPrimary)
                Divider().frame(height: 28).overlay(AppTheme.cardBorder)
                metricBlock(title: "正式 / 热身", value: "\(stats.completedWorkingSets) / \(stats.completedWarmupSets)", color: AppTheme.workingBlue)
                Divider().frame(height: 28).overlay(AppTheme.cardBorder)
                metricBlock(title: "正式容量", value: Formatters.volume(stats.workingVolumeKg), color: AppTheme.primaryAccent)
            }
            .glassCard(padding: 12)
        }
    }

    private func metricBlock(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
    }

    private var floatingRestTimerBar: some View {
        VStack(spacing: 10) {
            ProgressView(value: restTimer.progress)
                .tint(AppTheme.primaryAccent)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Formatters.countdown(restTimer.remainingSeconds))
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(AppTheme.primaryAccent)
                    if let next = restTimer.nextSet {
                        Text("下一组：\(next.exerciseName) · \(next.setType.displayName)")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer()

                HStack(spacing: 8) {
                    restAdjustButton("-15s") { adjustRest(by: -15) }
                    restAdjustButton("+15s") { adjustRest(by: 15) }
                    Button("跳过") { adjustRest(by: nil) }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(AppTheme.primaryAccent)
                    .clipShape(Capsule())
                }
            }
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppTheme.primaryAccent.opacity(0.4), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
    }

    private func restAdjustButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(label, action: action)
            .font(.caption.weight(.semibold).monospacedDigit())
            .foregroundStyle(AppTheme.textPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(AppTheme.elevatedSurface)
            .clipShape(Capsule())
    }

    private func adjustRest(by delta: Int?) {
        if let delta { restTimer.adjust(by: delta) }
        else { restTimer.skip() }
        watchSync.syncActiveSession(session, restEndDate: restTimer.endDateSnapshot)
    }

    @discardableResult
    private func saveProgress(restSeconds: Int? = nil) -> Bool {
        guard session.status == .inProgress else { return false }
        do {
            try modelContext.save()
            if let restSeconds {
                if restSeconds > 0, let nextSet = WorkoutEngine.nextIncompleteSet(in: session) {
                    restTimer.start(seconds: restSeconds, nextSet: nextSet, audioCue: audioCueService)
                } else {
                    restTimer.skip()
                }
            }
            watchSync.syncActiveSession(session, restEndDate: restTimer.endDateSnapshot)
            return true
        } catch {
            saveError = "修改暂留在当前页面，请重试。\n\(error.localizedDescription)"
            return false
        }
    }

    private func deleteExercise(_ exercise: ExerciseEntry) {
        session.exercises.removeAll { $0.id == exercise.id }
        modelContext.delete(exercise)
        WorkoutEngine.reindexExercises(in: session)
        saveProgress()
    }
}

private struct ActiveExerciseCard: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var exercise: ExerciseEntry
    let onChange: () -> Void
    let onSetCompleted: (Int) -> Void
    let onDeleteExercise: () -> Void

    @State private var showRenameAlert = false
    @State private var renameText = ""
    @State private var showDeleteConfirm = false

    private let restOptions = [0, 45, 60, 90, 120, 150, 180]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Button {
                    renameText = exercise.name
                    showRenameAlert = true
                } label: {
                    HStack(spacing: 6) {
                        Text(exercise.name)
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                        Image(systemName: "pencil")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textTertiary)
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                Menu {
                    ForEach(restOptions, id: \.self) { seconds in
                        Button(seconds == 0 ? "关闭组间休息" : "休息 \(seconds) 秒") {
                            exercise.defaultRestSeconds = seconds
                            onChange()
                        }
                    }
                } label: {
                    Text(exercise.defaultRestSeconds == 0 ? "无休息" : "\(exercise.defaultRestSeconds)s")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(AppTheme.workingBlue)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(AppTheme.workingBlue.opacity(0.15))
                        .clipShape(Capsule())
                }

                Menu {
                    Button("替换 / 重命名动作") {
                        renameText = exercise.name
                        showRenameAlert = true
                    }
                    Button("删除此动作", role: .destructive) {
                        showDeleteConfirm = true
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(width: 28, height: 28)
                }
            }

            HStack {
                Text("类型").frame(width: 34, alignment: .leading)
                Text("重量 (kg)").frame(maxWidth: .infinity)
                Text("次数").frame(maxWidth: .infinity)
                Text("完成").frame(width: 36)
                Spacer().frame(width: 24)
            }
            .font(.caption2)
            .foregroundStyle(AppTheme.textTertiary)

            ForEach(exercise.sortedSets) { set in
                ActiveSetRow(
                    set: set,
                    onChange: onChange,
                    onToggleComplete: { completed in
                        onSetCompleted(completed ? exercise.defaultRestSeconds : 0)
                    },
                    onDelete: {
                        exercise.sets.removeAll { $0.id == set.id }
                        modelContext.delete(set)
                        WorkoutEngine.reindexSets(in: exercise)
                        onChange()
                    }
                )
            }

            HStack(spacing: 10) {
                Button {
                    let added = WorkoutEngine.addSet(to: exercise)
                    added.type = .warmup
                    onChange()
                } label: {
                    Label("加热身组", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.warmupAmber)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(AppTheme.warmupAmber.opacity(0.14))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    _ = WorkoutEngine.addSet(to: exercise)
                    onChange()
                } label: {
                    Label("加一组", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(AppTheme.elevatedSurface)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .glassCard()
        .alert("替换 / 重命名动作", isPresented: $showRenameAlert) {
            TextField("新动作名称", text: $renameText)
            Button("确定") {
                let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    exercise.name = trimmed
                    onChange()
                }
            }
            Button("取消", role: .cancel) {}
        }
        .alert("确认删除「\(exercise.name)」？", isPresented: $showDeleteConfirm) {
            Button("删除", role: .destructive, action: onDeleteExercise)
            Button("取消", role: .cancel) {}
        }
    }
}

private struct ActiveSetRow: View {
    @Bindable var set: SetEntry
    let onChange: () -> Void
    let onToggleComplete: (Bool) -> Void
    let onDelete: () -> Void
    @State private var confirmDelete = false

    var body: some View {
        HStack(spacing: 8) {
            SetTypeBadgeButton(type: set.type) {
                set.type = set.type.next()
                onChange()
            }

            OptionalWeightField(weight: Binding(
                get: { set.weightKg }, set: { set.weightKg = $0; onChange() }
            ))
            OptionalRepsField(reps: Binding(
                get: { set.reps }, set: { set.reps = $0; onChange() }
            ))

            Button {
                set.isCompleted.toggle()
                set.completedAt = set.isCompleted ? Date() : nil
                onToggleComplete(set.isCompleted)
            } label: {
                Image(systemName: set.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(set.isCompleted ? AppTheme.primaryAccent : AppTheme.textTertiary)
                    .frame(width: 36, height: 32)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(set.isCompleted ? "撤销完成" : "完成这组")

            Button(role: .destructive) {
                confirmDelete = true
            } label: {
                Image(systemName: "minus.circle")
                    .foregroundStyle(AppTheme.textTertiary)
                    .frame(width: 24, height: 28)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("删除这组")
        }
        .alert("删除这组训练？", isPresented: $confirmDelete) {
            Button("删除", role: .destructive, action: onDelete)
            Button("取消", role: .cancel) {}
        }
        .opacity(set.isCompleted ? 0.78 : 1.0)
    }
}

private struct FinishWorkoutSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Bindable var session: WorkoutSession
    let linkedTemplate: WorkoutTemplate?
    let onConfirmedFinish: () -> Void

    @State private var discardIncompleteSets = true
    @State private var syncBackToTemplate = false
    @State private var didFinish = false
    @State private var saveError: String?

    private var stats: SessionStats {
        WorkoutEngine.calculateStats(for: session)
    }

    private var templateHasDiff: Bool {
        guard let linkedTemplate else { return false }
        return WorkoutEngine.hasChanges(session: session, comparedTo: linkedTemplate)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        VStack(spacing: 12) {
                            Text("本次训练总结")
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)

                            HStack {
                                summaryItem("正式组", "\(stats.completedWorkingSets)", AppTheme.workingBlue)
                                summaryItem("热身组", "\(stats.completedWarmupSets)", AppTheme.warmupAmber)
                                summaryItem("正式容量", Formatters.volume(stats.workingVolumeKg), AppTheme.primaryAccent)
                            }
                        }
                        .glassCard()

                        if stats.incompleteSets > 0 {
                            VStack(alignment: .leading, spacing: 8) {
                                Toggle(isOn: $discardIncompleteSets) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("保存时移除 \(stats.incompleteSets) 个未完成组")
                                            .foregroundStyle(AppTheme.textPrimary)
                                        Text("仅保留实际完成的数据，历史记录更干净")
                                            .font(.caption)
                                            .foregroundStyle(AppTheme.textSecondary)
                                    }
                                }
                                .tint(AppTheme.primaryAccent)
                            }
                            .glassCard()
                        }

                        if let template = linkedTemplate, templateHasDiff {
                            VStack(alignment: .leading, spacing: 8) {
                                Toggle(isOn: $syncBackToTemplate) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("将本次调整更新到模板《\(template.name)》")
                                            .foregroundStyle(AppTheme.textPrimary)
                                        Text("模板保留本次调整后的全部组，包括未完成组。移除未完成组只影响本次历史。")
                                            .font(.caption)
                                            .foregroundStyle(AppTheme.textSecondary)
                                    }
                                }
                                .tint(AppTheme.primaryAccent)
                            }
                            .glassCard()
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("训练感受 / 备注（可选）")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                            TextField("例如：最后一组卧推有点吃力，下次保持重量", text: $session.notes, axis: .vertical)
                                .lineLimit(2...4)
                                .foregroundStyle(AppTheme.textPrimary)
                                .padding(10)
                                .background(AppTheme.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .glassCard()

                        Button {
                            completeSession()
                        } label: {
                            Text("确认完成并保存")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(AppTheme.primaryAccent)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(didFinish)
                    }
                    .padding()
                }
            }
            .alert("未能结束训练", isPresented: Binding(
                get: { saveError != nil }, set: { if !$0 { saveError = nil } }
            )) { Button("好", role: .cancel) {} } message: { Text(saveError ?? "") }
            .navigationTitle("结束训练")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("继续练") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
    }

    private func summaryItem(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
            Text(value)
                .font(.headline.monospacedDigit())
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
    }

    private func completeSession() {
        guard !didFinish else { return }
        do {
            try WorkoutEngine.finish(
                session, discardIncompleteSets: discardIncompleteSets,
                update: syncBackToTemplate ? linkedTemplate : nil, in: modelContext
            )
            didFinish = true
            dismiss()
            onConfirmedFinish()
        } catch {
            saveError = "请检查后重试。\n\(error.localizedDescription)"
        }
    }
}
