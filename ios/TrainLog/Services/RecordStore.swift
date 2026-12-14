import Foundation
import SwiftData

@MainActor
enum RecordStore {
    static func commit(in context: ModelContext, _ changes: () throws -> Void) throws {
        if context.hasChanges { try context.save() }
        do {
            try changes()
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    static func saveTemplate(_ draft: TemplateDraft, in context: ModelContext) throws {
        try validate(draft)
        try commit(in: context) {
            context.insert(AIDraftParser.makeWorkoutTemplate(from: draft))
        }
    }

    static func activate(_ draft: WeeklyPlanDraft, in context: ModelContext) throws {
        guard !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              draft.days.count == Weekday.allCases.count,
              Set(draft.days.map(\.weekday)).count == Weekday.allCases.count,
              draft.days.contains(where: { !$0.isRestDay }) else {
            throw AIError.invalidResponse("请检查计划名称和一周七天的安排")
        }
        for day in draft.days {
            guard day.isRestDay == (day.templateDraft == nil),
                  !day.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw AIError.invalidResponse("请检查\(day.weekday.fullLabel)的安排")
            }
            if let template = day.templateDraft { try validate(template) }
        }

        let existing = try context.fetch(FetchDescriptor<WeeklyPlan>())
        let result = AIDraftParser.materializeWeeklyPlan(from: draft)
        try commit(in: context) {
            for plan in existing { context.delete(plan) }
            for template in result.templates { context.insert(template) }
            context.insert(result.plan)
        }
    }

    static func validate(_ template: TemplateDraft) throws {
        guard !template.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !template.exercises.isEmpty else {
            throw AIError.invalidResponse("请填写模板名称并保留至少一个动作")
        }
        for exercise in template.exercises {
            guard !exercise.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  (0...600).contains(exercise.defaultRestSeconds), !exercise.sets.isEmpty else {
                throw AIError.invalidResponse("请检查动作名、组数和休息时间")
            }
            for set in exercise.sets {
                if let weight = set.weightKg, !AIDraftParser.isValidNumber(weight) {
                    throw AIError.invalidResponse("请检查重量")
                }
                if let reps = set.reps, reps < 0 || reps > Int32.max {
                    throw AIError.invalidResponse("请检查次数")
                }
            }
        }
    }

    static func saveMeal(_ draft: MealDraft, date: Date, in context: ModelContext) throws -> MealEntry {
        guard !draft.items.isEmpty, AIDraftParser.isValidNumber(draft.totalKcal) else {
            throw AIError.invalidResponse("请检查餐食和总热量")
        }
        for item in draft.items {
            guard !item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  AIDraftParser.isValidNumber(item.kcal),
                  [item.proteinG, item.carbsG, item.fatG].compactMap({ $0 }).allSatisfy(AIDraftParser.isValidNumber) else {
                throw AIError.invalidResponse("请填写食物名称，并检查热量和营养素数值")
            }
        }
        let meal = AIDraftParser.makeMealEntry(from: draft, now: date)
        try commit(in: context) { context.insert(meal) }
        return meal
    }
}
