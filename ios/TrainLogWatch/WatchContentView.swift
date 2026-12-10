import SwiftUI

struct WatchContentView: View {
    @EnvironmentObject private var manager: WatchWorkoutManager

    @State private var crownWeight: Double = 60
    @State private var editableReps: Int = 8
    @State private var editableType: WatchSetType = .working
    @State private var activeSetID: UUID?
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
                    Text("训练随手记")
                        .font(.headline)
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
                        manager.stopRestCountdown()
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
                            Text("\(String(format: "%.1f", crownWeight))")
                                .font(.title3.weight(.bold).monospacedDigit())
                            Text("kg (表冠)")
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                        .focusable(true)
                        .digitalCrownRotation($crownWeight, from: 0, through: 300, by: 2.5, sensitivity: .medium)

                        VStack(spacing: 1) {
                            HStack(spacing: 6) {
                                Button("-") { editableReps = max(1, editableReps - 1) }
                                    .buttonStyle(.plain)
                                Text("\(editableReps)")
                                    .font(.title3.weight(.bold).monospacedDigit())
                                Button("+") { editableReps += 1 }
                                    .buttonStyle(.plain)
                            }
                            Text("次")
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button {
                        manager.completeSet(
                            exerciseIndex: ptr.exerciseIndex,
                            setIndex: ptr.setIndex,
                            weightKg: crownWeight,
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
                .onChange(of: set.id) { _, _ in syncControls(with: set) }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title)
                        .foregroundStyle(.green)
                    Text("全部组已完成")
                        .font(.headline)
                    Button("结束并同步") {
                        manager.finishWorkout()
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

                Button("结束训练并同步") {
                    manager.finishWorkout()
                }
                .font(.caption.weight(.bold))
                .tint(.red)
                .padding(.top, 6)
            }
            .padding(.horizontal, 4)
        }
    }

    private func syncControls(with set: WatchSetSnapshot) {
        if activeSetID != set.id {
            activeSetID = set.id
            crownWeight = set.weightKg ?? 20
            editableReps = set.reps ?? 10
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
