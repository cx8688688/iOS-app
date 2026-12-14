import Foundation
import SwiftData

extension TemplateDraft {
    init(editing template: WorkoutTemplate?) {
        let exercises = (template?.sortedExercises ?? []).map { exercise in
            TemplateDraftExercise(
                id: exercise.id, name: exercise.name,
                defaultRestSeconds: exercise.defaultRestSeconds, notes: exercise.notes,
                sets: exercise.sortedSets.map {
                    WorkoutDraftSet(id: $0.id, type: $0.type, weightKg: $0.targetWeightKg, reps: $0.targetReps)
                }
            )
        }
        self.init(
            name: template?.name ?? "", notes: template?.notes ?? "",
            exercises: exercises, uncertainties: [], rawInput: ""
        )
    }
}

@MainActor
enum RecordStore {
    private struct ValidationError: LocalizedError {
        let reason: String
        var errorDescription: String? { reason }
    }

    nonisolated static func open(
        configuration: ModelConfiguration = ModelConfiguration(cloudKitDatabase: .none)
    ) async throws -> ModelContainer {
        try Task.checkCancellation()
        if !configuration.isStoredInMemoryOnly {
            try FileManager.default.createDirectory(
                at: configuration.url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
        }
        return try ModelContainer(
            for: WorkoutTemplate.self, TemplateExercise.self, TemplateSet.self, WorkoutSession.self,
            ExerciseEntry.self, SetEntry.self, MealEntry.self, FoodItem.self, WeeklyPlan.self, WeeklyPlanItem.self,
            configurations: configuration
        )
    }

    static func commit(in context: ModelContext, _ changes: () throws -> Void) throws {
        if context.hasChanges { try context.save() }
        do {
            try context.transaction(block: changes)
        } catch {
            if context.hasChanges { context.rollback() }
            throw error
        }
    }

    static func saveTemplate(
        _ draft: TemplateDraft, replacing existing: WorkoutTemplate? = nil, in context: ModelContext
    ) throws {
        try validate(name: draft.name, exercises: draft.exercises)
        try commit(in: context) {
            guard let existing else {
                context.insert(AIDraftParser.makeWorkoutTemplate(from: draft))
                return
            }
            guard existing.modelContext === context, !existing.isDeleted else {
                throw ValidationError(reason: "原模板已不可用")
            }
            existing.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.notes = draft.notes
            let previous = existing.exercises
            for old in previous where !draft.exercises.contains(where: { $0.id == old.id }) {
                context.delete(old)
            }
            existing.exercises = draft.exercises.enumerated().map { index, item in
                let exercise = previous.first { $0.id == item.id }
                    ?? TemplateExercise(id: item.id, order: index, name: item.name)
                exercise.order = index
                exercise.name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
                exercise.defaultRestSeconds = item.defaultRestSeconds
                exercise.notes = item.notes
                let rows = exercise.sets
                for old in rows where !item.sets.contains(where: { $0.id == old.id }) {
                    context.delete(old)
                }
                exercise.sets = item.sets.enumerated().map { position, row in
                    let set = rows.first { $0.id == row.id } ?? TemplateSet(id: row.id, order: position)
                    set.order = position
                    set.type = row.type
                    set.targetReps = row.reps
                    set.targetWeightKg = row.weightKg
                    return set
                }
                return exercise
            }
            existing.updatedAt = Date()
        }
    }

    static func activate(_ draft: WeeklyPlanDraft, in context: ModelContext) throws {
        guard !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              draft.days.count == Weekday.allCases.count,
              Set(draft.days.map(\.weekday)).count == Weekday.allCases.count,
              draft.days.contains(where: { !$0.isRestDay }) else {
            throw ValidationError(reason: "请检查计划名称和一周七天的安排")
        }
        for day in draft.days {
            guard day.isRestDay == (day.templateDraft == nil),
                  !day.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw ValidationError(reason: "请检查\(day.weekday.fullLabel)的安排")
            }
            if let template = day.templateDraft {
                try validate(name: template.name, exercises: template.exercises)
            }
        }

        var lookup = FetchDescriptor<WeeklyPlan>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        lookup.fetchLimit = 1
        let existing = try context.fetch(lookup).first
        try commit(in: context) {
            let result = AIDraftParser.materializeWeeklyPlan(from: draft, updating: existing)
            for template in result.templates { context.insert(template) }
            if existing == nil { context.insert(result.plan) }
        }
    }

    static func saveWorkout(_ draft: WorkoutDraft, date: Date, in context: ModelContext) throws {
        guard date.timeIntervalSinceReferenceDate.isFinite, date <= Date() else {
            throw ValidationError(reason: "已完成的训练时间不能晚于现在")
        }
        try validate(name: draft.title, exercises: draft.exercises)
        try commit(in: context) { context.insert(AIDraftParser.makeWorkoutSession(from: draft, now: date)) }
    }

    private static func validate(name: String, exercises: [TemplateDraftExercise]) throws {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !exercises.isEmpty, Set(exercises.map(\.id)).count == exercises.count else {
            throw ValidationError(reason: "请填写名称并保留至少一个动作")
        }
        for exercise in exercises {
            guard !exercise.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  (0...600).contains(exercise.defaultRestSeconds), !exercise.sets.isEmpty,
                  Set(exercise.sets.map(\.id)).count == exercise.sets.count else {
                throw ValidationError(reason: "请检查动作名、组数和休息时间")
            }
            for set in exercise.sets {
                if let weight = set.weightKg, !AIDraftParser.isValidNumber(weight) {
                    throw ValidationError(reason: "请检查重量")
                }
                if let reps = set.reps, reps < 0 || reps > Int32.max {
                    throw ValidationError(reason: "请检查次数")
                }
            }
        }
    }

    static func saveMeal(_ draft: MealDraft, date: Date, in context: ModelContext) throws -> MealEntry {
        guard date.timeIntervalSinceReferenceDate.isFinite, date <= Date() else {
            throw ValidationError(reason: "用餐时间不能晚于现在")
        }
        guard !draft.items.isEmpty, AIDraftParser.isValidNumber(draft.totalKcal) else {
            throw ValidationError(reason: "请检查餐食和总热量")
        }
        for item in draft.items {
            guard !item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  AIDraftParser.isValidNumber(item.kcal),
                  [item.proteinG, item.carbsG, item.fatG].compactMap({ $0 }).allSatisfy(AIDraftParser.isValidNumber) else {
                throw ValidationError(reason: "请填写食物名称，并检查热量和营养素数值")
            }
        }
        let meal = AIDraftParser.makeMealEntry(from: draft, now: date)
        try commit(in: context) { context.insert(meal) }
        return meal
    }
}
