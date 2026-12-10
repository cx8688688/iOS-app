import SwiftUI

struct WatchContentView: View {
    @EnvironmentObject private var manager: WatchWorkoutManager

    @State private var crownWeight: Double = 60
    @State private var editableReps: Int = 8
    @State private var editableType: WatchSetType = .working
    @State private var activeSetID: UUID?

    var body: some View {
        NavigationStack {
            if let session = manager.activeSession {
                activeWorkoutView(session)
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
                        .foregroundStyle(.green)
                    Text("训练随手记")
                        .font(.headline)
                }

                if manager.templates.isEmpty {
                    Text("在 iPhone 上打开 App 或开始训练后将自动同步模板与当前组")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 8)
                } else {
                    ForEach(manager.templates) { template in
                        Button {
                            manager.startTemplate(template)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(template.name)
                                    .font(.footnote.weight(.semibold))
                                    .lineLimit(1)
                                Text("正\(template.workingSetCount) · 热\(template.warmupSetCount)")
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

    private func activeWorkoutView(_ session: WatchSessionSnapshot) -> some View {
        VStack(spacing: 8) {
            if manager.isResting {
                VStack(spacing: 8) {
                    Text("组间休息")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(formatCountdown(manager.restRemainingSeconds))
                        .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.green)
                    Button("跳过休息") {
                        manager.stopRestCountdown()
                    }
                    .tint(.green)
                }
            } else if let ptr = session.firstIncompletePointer {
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

                    Text(exercise.name)
                        .font(.footnote.weight(.bold))
                        .lineLimit(1)

                    HStack(spacing: 10) {
                        VStack(spacing: 1) {
                            Text("\(String(format: "%.1f", crownWeight))")
                                .font(.title3.weight(.bold).monospacedDigit())
                            Text("kg (表冠调)")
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

                        Button("结束") {
                            manager.finishWorkout()
                        }
                        .font(.caption2)
                        .tint(.red)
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
