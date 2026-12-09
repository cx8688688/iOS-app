import SwiftData
import SwiftUI

struct TemplateEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Bindable var template: WorkoutTemplate

    @State private var showAddExerciseAlert = false
    @State private var newExerciseName = ""

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("模板名称")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                            TextField("例如：胸肩三头（推日）", text: $template.name)
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)
                                .padding(10)
                                .background(AppTheme.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                            Text("备注（可选）")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                            TextField("例如：肩袖充分热身", text: $template.notes)
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textPrimary)
                                .padding(10)
                                .background(AppTheme.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .glassCard()

                        ForEach(template.sortedExercises) { exercise in
                            TemplateExerciseCard(exercise: exercise) {
                                deleteExercise(exercise)
                            }
                        }

                        Button {
                            newExerciseName = ""
                            showAddExerciseAlert = true
                        } label: {
                            Label("添加动作", systemImage: "plus.circle.fill")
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
                    }
                    .padding()
                }
            }
            .navigationTitle("编辑模板")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") {
                        template.updatedAt = Date()
                        try? modelContext.save()
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(AppTheme.primaryAccent)
                }
            }
            .alert("添加动作", isPresented: $showAddExerciseAlert) {
                TextField("动作名称，如：哑铃飞鸟", text: $newExerciseName)
                Button("添加") {
                    let trimmed = newExerciseName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    let exercise = TemplateExercise(
                        order: template.exercises.count,
                        name: trimmed,
                        defaultRestSeconds: 90
                    )
                    exercise.template = template
                    let initialSet = TemplateSet(order: 0, type: .working)
                    initialSet.exercise = exercise
                    exercise.sets = [initialSet]
                    template.exercises.append(exercise)
                    try? modelContext.save()
                }
                Button("取消", role: .cancel) {}
            }
        }
    }

    private func deleteExercise(_ exercise: TemplateExercise) {
        template.exercises.removeAll { $0.id == exercise.id }
        modelContext.delete(exercise)
        for (idx, ex) in template.sortedExercises.enumerated() {
            ex.order = idx
        }
        try? modelContext.save()
    }
}

private struct TemplateExerciseCard: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var exercise: TemplateExercise
    let onDelete: () -> Void

    private let restOptions = [0, 45, 60, 90, 120, 150, 180]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                TextField("动作名称", text: $exercise.name)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)

                Menu {
                    ForEach(restOptions, id: \.self) { seconds in
                        Button(seconds == 0 ? "关闭组间休息" : "休息 \(seconds) 秒") {
                            exercise.defaultRestSeconds = seconds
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

                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.failureRed)
                }
                .buttonStyle(.plain)
            }

            HStack {
                Text("类型").frame(width: 34, alignment: .leading)
                Text("重量 (kg)").frame(maxWidth: .infinity)
                Text("次数").frame(maxWidth: .infinity)
                Spacer().frame(width: 28)
            }
            .font(.caption2)
            .foregroundStyle(AppTheme.textTertiary)

            ForEach(exercise.sortedSets) { set in
                TemplateSetRow(set: set) {
                    deleteSet(set)
                }
            }

            HStack(spacing: 10) {
                Button {
                    addSet(type: .warmup)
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
                    addSet(type: nil)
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
    }

    private func addSet(type forcedType: SetType?) {
        let last = exercise.sortedSets.last
        let newSet = TemplateSet(
            order: exercise.sets.count,
            type: forcedType ?? (last?.type ?? .working),
            targetWeightKg: last?.targetWeightKg,
            targetReps: last?.targetReps
        )
        newSet.exercise = exercise
        exercise.sets.append(newSet)
        try? modelContext.save()
    }

    private func deleteSet(_ set: TemplateSet) {
        exercise.sets.removeAll { $0.id == set.id }
        modelContext.delete(set)
        for (idx, item) in exercise.sortedSets.enumerated() {
            item.order = idx
        }
        try? modelContext.save()
    }
}

private struct TemplateSetRow: View {
    @Bindable var set: TemplateSet
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            SetTypeBadgeButton(type: set.type) {
                set.type = set.type.next()
            }

            OptionalWeightField(weight: $set.targetWeightKg)
            OptionalRepsField(reps: $set.targetReps)

            Button(action: onDelete) {
                Image(systemName: "minus.circle")
                    .foregroundStyle(AppTheme.textTertiary)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
        }
    }
}
