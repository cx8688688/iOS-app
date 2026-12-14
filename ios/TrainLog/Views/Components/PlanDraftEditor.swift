import SwiftUI

struct DraftDismissal: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    let hasUnsavedInput: Bool
    var isSaving = false
    var beforeClose: () -> Void = {}
    @State private var confirmClose = false

    func body(content: Content) -> some View {
        content
            .interactiveDismissDisabled(isSaving || hasUnsavedInput)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") {
                        beforeClose()
                        if hasUnsavedInput { confirmClose = true }
                        else { dismiss() }
                    }
                    .disabled(isSaving)
                }
            }
            .alert("放弃未保存的内容？", isPresented: $confirmClose) {
                Button("放弃并关闭", role: .destructive) { dismiss() }
                Button("继续编辑", role: .cancel) {}
            }
    }
}

struct ChangedDraftInputNotice: View {
    @Binding var inputChanged: Bool

    var body: some View {
        if inputChanged {
            VStack(alignment: .leading, spacing: 8) {
                Text("输入已更改。下方保留了上次的草稿，你可以重新生成，或继续核对上次结果。")
                Button("继续核对上次结果") { inputChanged = false }
                    .frame(minHeight: 44)
            }
            .font(.footnote)
            .glassCard()
        }
    }
}

struct DraftWarnings: View {
    let warnings: [String]

    var body: some View {
        if !warnings.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Label("请核对", systemImage: "exclamationmark.circle")
                    .font(.subheadline.bold())
                ForEach(Array(warnings.enumerated()), id: \.offset) { _, warning in
                    Text(verbatim: warning).font(.footnote)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(AppTheme.stickyNoteYellow, in: RoundedRectangle(cornerRadius: 12))
        }
    }
}

struct TemplateDraftEditor: View {
    @Binding var draft: TemplateDraft
    var showName = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            DraftWarnings(warnings: draft.uncertainties)
            if showName {
                TextField("模板名称", text: $draft.name)
                    .textFieldStyle(.roundedBorder)
                    .font(.headline)
            }
            if !draft.notes.isEmpty && showName {
                Text(verbatim: draft.notes).font(.footnote).foregroundStyle(.secondary)
            }
            DraftExerciseList(exercises: $draft.exercises, showRest: true)
        }
    }
}

struct DraftExerciseList: View {
    @Binding var exercises: [TemplateDraftExercise]
    let showRest: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach($exercises) { $exercise in
                VStack(alignment: .leading, spacing: 8) {
                    TextField("动作名称", text: $exercise.name)
                        .font(.subheadline.bold())
                        .accessibilityLabel("动作名称")
                    if !exercise.notes.isEmpty {
                        Text(verbatim: exercise.notes).font(.footnote).foregroundStyle(.secondary)
                    }
                    if showRest {
                        Stepper("休息 \(exercise.defaultRestSeconds) 秒", value: $exercise.defaultRestSeconds, in: 0...600, step: 15)
                            .font(.footnote)
                    }
                    HStack {
                        Text("组别")
                        Text("重量 kg").frame(maxWidth: .infinity)
                        Text("次数").frame(maxWidth: .infinity)
                        Color.clear.frame(width: 32, height: 1)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    ForEach($exercise.sets) { $set in
                        HStack(spacing: 6) {
                            SetTypeBadgeButton(type: set.type) { set.type = set.type.next() }
                            OptionalWeightField(weight: $set.weightKg)
                            OptionalRepsField(reps: $set.reps)
                            Button(role: .destructive) {
                                let id = set.id
                                exercise.sets.removeAll { $0.id == id }
                            } label: {
                                Image(systemName: "minus.circle")
                                    .frame(width: 32, height: 44)
                            }
                            .disabled(exercise.sets.count == 1)
                            .accessibilityLabel("移除这组")
                        }
                    }
                    HStack {
                        Button("加热身组") {
                            let index = exercise.sets.firstIndex { $0.type != .warmup } ?? exercise.sets.count
                            exercise.sets.insert(WorkoutDraftSet(type: .warmup), at: index)
                        }
                        Spacer()
                        Button("加一组") {
                            let last = exercise.sets.last
                            exercise.sets.append(WorkoutDraftSet(
                                type: last?.type ?? .working, weightKg: last?.weightKg, reps: last?.reps
                            ))
                        }
                        Spacer()
                        Button("移除动作", role: .destructive) {
                            let id = exercise.id
                            exercises.removeAll { $0.id == id }
                        }
                        .disabled(exercises.count == 1)
                    }
                    .font(.footnote.weight(.medium))
                    .frame(minHeight: 36)
                }
                .padding(12)
                .background(Color(white: 0.97), in: RoundedRectangle(cornerRadius: 14))
            }
            Button {
                exercises.append(TemplateDraftExercise(
                    name: "", defaultRestSeconds: 90, notes: "",
                    sets: [WorkoutDraftSet(type: .working, weightKg: nil, reps: nil)]
                ))
            } label: {
                Label("添加动作", systemImage: "plus.circle")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
    }
}

struct WeeklyPlanEditor: View {
    @Binding var draft: WeeklyPlanDraft

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("计划名称", text: $draft.name)
                .font(.headline)
                .textFieldStyle(.roundedBorder)
            if !draft.goalSummary.isEmpty {
                Text(verbatim: draft.goalSummary).font(.subheadline)
            }
            DraftWarnings(warnings: draft.uncertainties)
            Text("展开训练日可调换日期、修改动作和组数。重量和次数可以留空。")
                .font(.footnote).foregroundStyle(.secondary)
            ForEach($draft.days) { $day in
                Divider()
                if let template = Binding($day.templateDraft) {
                    DisclosureGroup {
                        Menu {
                            ForEach(draft.days.filter { $0.weekday != day.weekday }) { target in
                                Button("\(target.weekday.fullLabel) · \(target.label)") {
                                    draft.swapSchedule(day.weekday, with: target.weekday)
                                }
                            }
                        } label: {
                            Label("与其他日期互换", systemImage: "arrow.left.arrow.right")
                                .font(.subheadline.weight(.medium))
                                .frame(minHeight: 44)
                        }
                        TextField("当天模板名", text: $day.label)
                            .textFieldStyle(.roundedBorder)
                            .padding(.vertical, 8)
                        TemplateDraftEditor(draft: template, showName: false)
                    } label: {
                        HStack {
                            Text(day.weekday.fullLabel).bold()
                            Text(verbatim: day.label)
                            Spacer()
                            Text("\(template.wrappedValue.exercises.count) 动作")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        .font(.subheadline)
                        .frame(minHeight: 40)
                    }
                } else {
                    HStack {
                        Text(day.weekday.fullLabel)
                        Text(verbatim: day.label)
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            }
            if let advice = draft.dietAdvice {
                Divider()
                Text("饮食建议").font(.headline)
                Text(verbatim: advice).font(.subheadline)
            }
        }
    }
}
