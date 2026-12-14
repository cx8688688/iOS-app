import SwiftUI

struct WatchContentView: View {
    @EnvironmentObject private var manager: WatchWorkoutManager

    @State private var crownWeight: Double = 0
    @State private var weightSpecified = false
    @State private var editableReps: Int?
    @State private var confirmFinish = false
    @State private var editableType: WatchSetType = .working
    @State private var displayedSet: WatchSetSnapshot?
    @State private var selectedExerciseIndex: Int?
    @State private var activePage = 0

    var body: some View {
        NavigationStack {
            if let session = manager.activeSession {
                TabView(selection: $activePage) {
                    activeSetPage(session)
                        .tag(0)

                    exercisePickerPage(session)
                        .tag(1)
                }
                .tabViewStyle(.page)
                .alert("结束本次训练？", isPresented: $confirmFinish) {
                    Button("结束并同步") { manager.finishWorkout() }
                    Button("继续练", role: .cancel) {}
                } message: {
                    Text("未完成组不计入容量。")
                }
            } else {
                idleTemplatesView
            }
        }
    }

    private var idleTemplatesView: some View {
        ScrollView {
            VStack(spacing: 10) {
                HStack {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(.yellow)
                    Text("Vigor")
                        .font(.headline)
                }

                if let message = manager.healthMessage {
                    Text(message).font(.caption2).foregroundStyle(.orange)
                }
                if !manager.pendingFinishes.isEmpty {
                    Button("待回传 \(manager.pendingFinishes.count) 次 · 重试") { manager.retrySync() }
                        .font(.caption2)
                }
                if manager.templates.isEmpty {
                    Text("在 iPhone 上打开 App 同步模板后，可离线直接在手表开练")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 8)
                } else {
                    ForEach(manager.templates) { template in
                        Button {
                            selectedExerciseIndex = nil
                            activePage = 0
                            manager.startTemplate(template)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(template.name)
                                    .font(.footnote.weight(.semibold))
                                    .lineLimit(1)
                                Text("正\(template.workingSetCount) · 热\(template.warmupSetCount)\(template.exercises.isEmpty ? "" : " · 可离线")")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .disabled(template.exercises.isEmpty)
                    }
                }
            }
            .padding(.horizontal, 6)
        }
    }

    private func resolvePointer(in session: WatchSessionSnapshot) -> (exerciseIndex: Int, setIndex: Int)? {
        if let chosen = selectedExerciseIndex,
           chosen < session.exercises.count,
           let nextSetIdx = session.exercises[chosen].sets.firstIndex(where: { !$0.isCompleted }) {
            return (chosen, nextSetIdx)
        }
        return session.firstIncompletePointer
    }

    private func activeSetPage(_ session: WatchSessionSnapshot) -> some View {
        VStack(spacing: 8) {
            if manager.isResting {
                VStack(spacing: 8) {
                    Text("组间休息")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(formatCountdown(manager.restRemainingSeconds))
                        .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.yellow)
                    Button("跳过休息") {
                        manager.skipRest()
                    }
                    .tint(.yellow)
                }
            } else if let ptr = resolvePointer(in: session) {
                let exercise = session.exercises[ptr.exerciseIndex]
                let set = exercise.sets[ptr.setIndex]

                VStack(spacing: 6) {
                    HStack {
                        HStack(spacing: 3) {
                            Image(systemName: "heart.fill")
                                .foregroundStyle(.red)
                                .font(.caption2)
                            Text(manager.heartRateBPM > 0 ? "\(Int(manager.heartRateBPM))" : "--")
                                .font(.caption.weight(.bold).monospacedDigit())
                        }
                        Spacer()
                        Button {
                            editableType = editableType.next()
                        } label: {
                            Text(editableType.displayName)
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(badgeColor(editableType).opacity(0.25))
                                .foregroundStyle(badgeColor(editableType))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        activePage = 1
                    } label: {
                        HStack(spacing: 4) {
                            Text(exercise.name)
                                .font(.footnote.weight(.bold))
                                .lineLimit(1)
                            Image(systemName: "chevron.left.chevron.right")
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)

                    HStack(spacing: 10) {
                        VStack(spacing: 1) {
                            Text(weightSpecified ? crownWeight.formatted(.number.precision(.fractionLength(0...3))) : "—")
                                .font(.title3.weight(.bold).monospacedDigit())
                            Text("kg (表冠)")
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                        .focusable(true)
                        .digitalCrownRotation(Binding(
                            get: { crownWeight },
                            set: { value in
                                crownWeight = value
                                weightSpecified = true
                            }
                        ), from: 0, through: max(300, crownWeight), by: 2.5, sensitivity: .medium)

                        VStack(spacing: 1) {
                            HStack(spacing: 6) {
                                Button("-") { editableReps = max(0, (editableReps ?? 0) - 1) }
                                    .buttonStyle(.plain)
                                Text(editableReps.map(String.init) ?? "—")
                                    .font(.title3.weight(.bold).monospacedDigit())
                                Button("+") { editableReps = (editableReps ?? 0) + 1 }
                                    .buttonStyle(.plain)
                            }
                            Text("次")
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button {
                        guard displayedSet?.id == set.id else { return }
                        manager.completeSet(
                            exerciseIndex: ptr.exerciseIndex,
                            setIndex: ptr.setIndex,
                            weightKg: weightSpecified ? crownWeight : nil,
                            reps: editableReps,
                            type: editableType
                        )
                    } label: {
                        Text("完成第 \(ptr.setIndex + 1) 组")
                            .font(.footnote.weight(.bold))
                            .frame(maxWidth: .infinity)
                    }
                    .tint(.green)

                    HStack(spacing: 6) {
                        Button("+ 加组") {
                            manager.addSet(exerciseIndex: ptr.exerciseIndex)
                        }
                        .font(.caption2)

                        Button("切动作") {
                            activePage = 1
                        }
                        .font(.caption2)
                        .tint(.blue)
                    }
                }
                .onAppear { syncControls(with: set) }
                .onChange(of: set) { _, _ in syncControls(with: set) }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title)
                        .foregroundStyle(.green)
                    Text(session.exercises.isEmpty ? "请在手机添加动作" : "全部组已完成")
                        .font(.headline)
                    Button("结束并同步") {
                        confirmFinish = true
                    }
                    .tint(.green)
                }
            }
        }
        .padding(.horizontal, 4)
    }

    private func exercisePickerPage(_ session: WatchSessionSnapshot) -> some View {
        ScrollView {
            VStack(spacing: 8) {
                Text("切换动作")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)

                ForEach(Array(session.exercises.enumerated()), id: \.element.id) { idx, exercise in
                    let doneCount = exercise.sets.filter(\.isCompleted).count
                    let totalCount = exercise.sets.count
                    let allDone = doneCount == totalCount && totalCount > 0

                    Button {
                        selectedExerciseIndex = idx
                        activePage = 0
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(exercise.name)
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                Text("\(doneCount)/\(totalCount) 组")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if allDone {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            } else if selectedExerciseIndex == idx {
                                Image(systemName: "arrow.right.circle.fill")
                                    .foregroundStyle(.yellow)
                            }
                        }
                    }
                }

                if let message = manager.healthMessage {
                    Text(message).font(.caption2).foregroundStyle(.orange)
                } else if manager.activeCalories > 0 {
                    Text("本次活动 \(manager.activeCalories, specifier: "%.0f") kcal")
                        .font(.caption2.monospacedDigit())
                }
                if let message = manager.syncError {
                    Text(message).font(.caption2)
                    Button("重试同步") { manager.retrySync() }
                }
                Button("结束训练并同步") {
                    confirmFinish = true
                }
                .font(.caption.weight(.bold))
                .tint(.red)
                .padding(.top, 6)
            }
            .padding(.horizontal, 4)
        }
    }

    private func syncControls(with set: WatchSetSnapshot) {
        if displayedSet != set {
            displayedSet = set
            crownWeight = set.weightKg ?? 0
            weightSpecified = set.weightKg != nil
            editableReps = set.reps
            editableType = set.type
        }
    }

    private func badgeColor(_ type: WatchSetType) -> Color {
        switch type {
        case .warmup: return .orange
        case .working: return .blue
        case .dropset: return .purple
        case .failure: return .red
        }
    }

    private func formatCountdown(_ seconds: Int) -> String {
        let safe = max(0, seconds)
        return String(format: "%02d:%02d", safe / 60, safe % 60)
    }
}
