import Foundation

enum AIDraftParser {
    private struct RawWorkoutPayload: Decodable {
        let title: String?
        let exercises: [RawWorkoutExercise]?
        let notes: String?
        let uncertainties: [String]?
    }

    private struct RawWorkoutExercise: Decodable {
        let name: String?
        let notes: String?
        let sets: [RawWorkoutSet]?
    }

    private struct RawWorkoutSet: Decodable {
        let type: String?
        let weight_kg: Double?
        let reps: Int?
    }

    private struct RawTemplatePayload: Decodable {
        let name: String?
        let notes: String?
        let exercises: [RawTemplateExercise]?
        let uncertainties: [String]?
    }

    private struct RawTemplateExercise: Decodable {
        let name: String?
        let default_rest_seconds: Int?
        let notes: String?
        let sets: [RawWorkoutSet]?
    }

    private struct RawWeeklyPlanPayload: Decodable {
        let name: String?
        let goal_summary: String?
        let days: [RawWeeklyPlanDay]?
        let uncertainties: [String]?
    }

    private struct RawWeeklyPlanDay: Decodable {
        let weekday: Int?
        let is_rest_day: Bool?
        let label: String?
        let exercises: [RawTemplateExercise]?
    }

    private struct RawMealPayload: Decodable {
        let meal_type: String?
        let items: [RawMealItem]?
        let notes: String?
        let uncertainties: [String]?
    }

    private struct RawMealItem: Decodable {
        let name: String?
        let portion: String?
        let kcal: Double?
        let protein_g: Double?
        let carbs_g: Double?
        let fat_g: Double?
    }

    static func extractJSONString(from content: String) -> String {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("```") {
            let lines = trimmed.components(separatedBy: .newlines)
            if lines.count >= 3, lines.last?.trimmingCharacters(in: .whitespacesAndNewlines) == "```" {
                return lines.dropFirst().dropLast().joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return trimmed
    }

    static func parseWorkoutDraft(from content: String, rawInput: String) throws -> WorkoutDraft {
        let jsonString = extractJSONString(from: content)
        guard let data = jsonString.data(using: .utf8) else {
            throw AIError.invalidResponse("响应不是有效 UTF-8 文本")
        }

        let decoded: RawWorkoutPayload
        do {
            decoded = try JSONDecoder().decode(RawWorkoutPayload.self, from: data)
        } catch {
            throw AIError.invalidResponse("无法解析训练 JSON 结构")
        }

        guard let rawExercises = decoded.exercises, !rawExercises.isEmpty else {
            throw AIError.invalidResponse("未识别到已完成的训练动作")
        }

        var exercises: [WorkoutDraftExercise] = []
        for rawEx in rawExercises {
            let name = (rawEx.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else {
                throw AIError.invalidResponse("存在空动作名称")
            }

            let rawSets = rawEx.sets ?? []
            guard !rawSets.isEmpty else {
                throw AIError.invalidResponse("动作「\(name)」缺少组数据")
            }

            var sets: [WorkoutDraftSet] = []
            for rawSet in rawSets {
                if let w = rawSet.weight_kg, (!w.isFinite || w < 0) {
                    throw AIError.invalidResponse("动作「\(name)」存在非法重量")
                }
                if let r = rawSet.reps, r < 0 {
                    throw AIError.invalidResponse("动作「\(name)」存在非法次数")
                }
                let setType = mapSetType(rawSet.type)
                sets.append(WorkoutDraftSet(type: setType, weightKg: rawSet.weight_kg, reps: rawSet.reps))
            }

            exercises.append(WorkoutDraftExercise(
                name: name,
                notes: (rawEx.notes ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                sets: sets
            ))
        }

        let title = (decoded.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return WorkoutDraft(
            title: title.isEmpty ? "AI 随手记训练" : title,
            exercises: exercises,
            notes: (decoded.notes ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            uncertainties: (decoded.uncertainties ?? []).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty },
            rawInput: rawInput
        )
    }

    static func parseTemplateDraft(from content: String, rawInput: String) throws -> TemplateDraft {
        let jsonString = extractJSONString(from: content)
        guard let data = jsonString.data(using: .utf8) else {
            throw AIError.invalidResponse("响应不是有效 UTF-8 文本")
        }

        let decoded: RawTemplatePayload
        do {
            decoded = try JSONDecoder().decode(RawTemplatePayload.self, from: data)
        } catch {
            throw AIError.invalidResponse("无法解析训练模板 JSON 结构")
        }

        guard let rawExercises = decoded.exercises, !rawExercises.isEmpty else {
            throw AIError.invalidResponse("未生成任何训练动作")
        }

        var exercises: [TemplateDraftExercise] = []
        for rawEx in rawExercises {
            let exName = (rawEx.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !exName.isEmpty else {
                throw AIError.invalidResponse("存在空动作名称")
            }

            let rawSets = rawEx.sets ?? []
            guard !rawSets.isEmpty else {
                throw AIError.invalidResponse("动作「\(exName)」缺少组配置")
            }

            var sets: [WorkoutDraftSet] = []
            for rawSet in rawSets {
                if let w = rawSet.weight_kg, (!w.isFinite || w < 0) {
                    throw AIError.invalidResponse("动作「\(exName)」存在非法重量")
                }
                if let r = rawSet.reps, r < 0 {
                    throw AIError.invalidResponse("动作「\(exName)」存在非法次数")
                }
                sets.append(WorkoutDraftSet(
                    type: mapSetType(rawSet.type),
                    weightKg: rawSet.weight_kg,
                    reps: rawSet.reps
                ))
            }

            let rest = max(0, min(600, rawEx.default_rest_seconds ?? 90))
            exercises.append(TemplateDraftExercise(
                name: exName,
                defaultRestSeconds: rest,
                notes: (rawEx.notes ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                sets: sets
            ))
        }

        let templateName = (decoded.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return TemplateDraft(
            name: templateName.isEmpty ? "AI 训练模板" : templateName,
            notes: (decoded.notes ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            exercises: exercises,
            uncertainties: (decoded.uncertainties ?? []).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty },
            rawInput: rawInput
        )
    }

    static func makeWorkoutTemplate(from draft: TemplateDraft, now: Date = Date()) -> WorkoutTemplate {
        let template = WorkoutTemplate(
            name: draft.name.isEmpty ? "AI 训练模板" : draft.name,
            notes: draft.notes,
            createdAt: now,
            updatedAt: now
        )
        template.exercises = draft.exercises.enumerated().map { exIdx, draftEx in
            let ex = TemplateExercise(
                order: exIdx,
                name: draftEx.name,
                defaultRestSeconds: draftEx.defaultRestSeconds,
                notes: draftEx.notes
            )
            ex.template = template
            ex.sets = draftEx.sets.enumerated().map { setIdx, draftSet in
                let set = TemplateSet(
                    order: setIdx,
                    type: draftSet.type,
                    targetWeightKg: draftSet.weightKg,
                    targetReps: draftSet.reps
                )
                set.exercise = ex
                return set
            }
            return ex
        }
        return template
    }

    static func parseWeeklyPlanDraft(from content: String, rawInput: String) throws -> WeeklyPlanDraft {
        let jsonString = extractJSONString(from: content)
        guard let data = jsonString.data(using: .utf8) else {
            throw AIError.invalidResponse("响应不是有效 UTF-8 文本")
        }

        let decoded: RawWeeklyPlanPayload
        do {
            decoded = try JSONDecoder().decode(RawWeeklyPlanPayload.self, from: data)
        } catch {
            throw AIError.invalidResponse("无法解析周计划 JSON 结构")
        }

        guard let rawDays = decoded.days, !rawDays.isEmpty else {
            throw AIError.invalidResponse("未生成任何周计划日程")
        }

        var mappedByDay: [Weekday: WeeklyPlanDayDraft] = [:]
        for rawDay in rawDays {
            guard let wInt = rawDay.weekday, let weekday = Weekday(rawValue: wInt) else { continue }
            let isRest = rawDay.is_rest_day ?? ((rawDay.exercises ?? []).isEmpty)
            let label = (rawDay.label ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

            if isRest {
                mappedByDay[weekday] = WeeklyPlanDayDraft(
                    weekday: weekday,
                    isRestDay: true,
                    label: label.isEmpty ? "休息日" : label,
                    templateDraft: nil
                )
            } else {
                let rawExercises = rawDay.exercises ?? []
                guard !rawExercises.isEmpty else {
                    mappedByDay[weekday] = WeeklyPlanDayDraft(
                        weekday: weekday,
                        isRestDay: true,
                        label: label.isEmpty ? "休息日" : label,
                        templateDraft: nil
                    )
                    continue
                }

                var parsedExercises: [TemplateDraftExercise] = []
                for rawEx in rawExercises {
                    let exName = (rawEx.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !exName.isEmpty else { continue }
                    let rawSets = rawEx.sets ?? []
                    guard !rawSets.isEmpty else { continue }

                    var sets: [WorkoutDraftSet] = []
                    for rawSet in rawSets {
                        if let w = rawSet.weight_kg, (!w.isFinite || w < 0) {
                            throw AIError.invalidResponse("周计划动作「\(exName)」存在非法重量")
                        }
                        if let r = rawSet.reps, r < 0 {
                            throw AIError.invalidResponse("周计划动作「\(exName)」存在非法次数")
                        }
                        sets.append(WorkoutDraftSet(
                            type: mapSetType(rawSet.type),
                            weightKg: rawSet.weight_kg,
                            reps: rawSet.reps
                        ))
                    }
                    let rest = max(0, min(600, rawEx.default_rest_seconds ?? 90))
                    parsedExercises.append(TemplateDraftExercise(
                        name: exName,
                        defaultRestSeconds: rest,
                        notes: (rawEx.notes ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                        sets: sets
                    ))
                }

                let finalLabel = label.isEmpty ? "\(weekday.fullLabel)训练" : label
                let templateDraft = TemplateDraft(
                    name: finalLabel,
                    notes: decoded.goal_summary ?? "",
                    exercises: parsedExercises,
                    uncertainties: [],
                    rawInput: rawInput
                )
                mappedByDay[weekday] = WeeklyPlanDayDraft(
                    weekday: weekday,
                    isRestDay: parsedExercises.isEmpty,
                    label: finalLabel,
                    templateDraft: parsedExercises.isEmpty ? nil : templateDraft
                )
            }
        }

        let orderedDays: [WeeklyPlanDayDraft] = Weekday.allCases.map { day in
            mappedByDay[day] ?? WeeklyPlanDayDraft(weekday: day, isRestDay: true, label: "休息日", templateDraft: nil)
        }

        let hasTrainingDay = orderedDays.contains { !$0.isRestDay && $0.templateDraft != nil }
        guard hasTrainingDay else {
            throw AIError.invalidResponse("周计划中未包含有效训练日")
        }

        let planName = (decoded.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return WeeklyPlanDraft(
            name: planName.isEmpty ? "AI 个性化周计划" : planName,
            goalSummary: (decoded.goal_summary ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            days: orderedDays,
            uncertainties: (decoded.uncertainties ?? []).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        )
    }

    static func materializeWeeklyPlan(
        from draft: WeeklyPlanDraft,
        now: Date = Date()
    ) -> (plan: WeeklyPlan, templates: [WorkoutTemplate]) {
        let plan = WeeklyPlan(
            name: draft.name,
            goalSummary: draft.goalSummary,
            createdAt: now,
            updatedAt: now
        )
        var createdTemplates: [WorkoutTemplate] = []
        var planItems: [WeeklyPlanItem] = []

        for dayDraft in draft.days {
            if !dayDraft.isRestDay, let tplDraft = dayDraft.templateDraft {
                let template = makeWorkoutTemplate(from: tplDraft, now: now)
                createdTemplates.append(template)
                let item = WeeklyPlanItem(
                    weekday: dayDraft.weekday,
                    label: dayDraft.label,
                    templateId: template.id,
                    isRestDay: false
                )
                item.plan = plan
                planItems.append(item)
            } else {
                let item = WeeklyPlanItem(
                    weekday: dayDraft.weekday,
                    label: dayDraft.label.isEmpty ? "休息日" : dayDraft.label,
                    templateId: nil,
                    isRestDay: true
                )
                item.plan = plan
                planItems.append(item)
            }
        }

        plan.days = planItems
        return (plan, createdTemplates)
    }

    static func parseMealDraft(from content: String, rawInput: String) throws -> MealDraft {
        let jsonString = extractJSONString(from: content)
        guard let data = jsonString.data(using: .utf8) else {
            throw AIError.invalidResponse("响应不是有效 UTF-8 文本")
        }

        let decoded: RawMealPayload
        do {
            decoded = try JSONDecoder().decode(RawMealPayload.self, from: data)
        } catch {
            throw AIError.invalidResponse("无法解析饮食热量 JSON 结构")
        }

        guard let rawItems = decoded.items, !rawItems.isEmpty else {
            throw AIError.invalidResponse("未识别到食物条目")
        }

        var items: [MealDraftItem] = []
        for rawItem in rawItems {
            let name = (rawItem.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else {
                throw AIError.invalidResponse("存在空食物名称")
            }
            guard let kcal = rawItem.kcal, kcal.isFinite, kcal >= 0 else {
                throw AIError.invalidResponse("食物「\(name)」的热量数值无效")
            }
            if let p = rawItem.protein_g, (!p.isFinite || p < 0) {
                throw AIError.invalidResponse("食物「\(name)」蛋白质数值无效")
            }
            if let c = rawItem.carbs_g, (!c.isFinite || c < 0) {
                throw AIError.invalidResponse("食物「\(name)」碳水数值无效")
            }
            if let f = rawItem.fat_g, (!f.isFinite || f < 0) {
                throw AIError.invalidResponse("食物「\(name)」脂肪数值无效")
            }

            items.append(MealDraftItem(
                name: name,
                portion: (rawItem.portion ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                kcal: kcal,
                proteinG: rawItem.protein_g,
                carbsG: rawItem.carbs_g,
                fatG: rawItem.fat_g
            ))
        }

        let mealType = MealType(rawValue: (decoded.meal_type ?? "").lowercased()) ?? .lunch
        return MealDraft(
            mealType: mealType,
            items: items,
            notes: (decoded.notes ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            uncertainties: (decoded.uncertainties ?? []).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty },
            rawInput: rawInput
        )
    }

    static func makeWorkoutSession(from draft: WorkoutDraft, now: Date = Date()) -> WorkoutSession {
        let combinedNotes: String
        if draft.rawInput.isEmpty {
            combinedNotes = draft.notes
        } else if draft.notes.isEmpty {
            combinedNotes = "原文：\(draft.rawInput)"
        } else {
            combinedNotes = "\(draft.notes)\n\n原文：\(draft.rawInput)"
        }

        let session = WorkoutSession(
            templateId: nil,
            title: draft.title.isEmpty ? "AI 随手记训练" : draft.title,
            startedAt: now,
            endedAt: now,
            status: .completed,
            notes: combinedNotes
        )

        session.exercises = draft.exercises.enumerated().map { exIdx, draftEx in
            let entry = ExerciseEntry(order: exIdx, name: draftEx.name, defaultRestSeconds: 90, notes: draftEx.notes)
            entry.session = session
            entry.sets = draftEx.sets.enumerated().map { setIdx, draftSet in
                let setEntry = SetEntry(
                    order: setIdx,
                    type: draftSet.type,
                    weightKg: draftSet.weightKg,
                    reps: draftSet.reps,
                    isCompleted: true,
                    completedAt: now
                )
                setEntry.exercise = entry
                return setEntry
            }
            return entry
        }

        return session
    }

    static func makeMealEntry(from draft: MealDraft, now: Date = Date()) -> MealEntry {
        let entry = MealEntry(
            loggedAt: now,
            mealType: draft.mealType,
            notes: draft.notes,
            rawInput: draft.rawInput
        )
        entry.items = draft.items.enumerated().map { idx, item in
            let food = FoodItem(
                order: idx,
                name: item.name,
                portion: item.portion,
                kcal: item.kcal,
                proteinG: item.proteinG,
                carbsG: item.carbsG,
                fatG: item.fatG
            )
            food.meal = entry
            return food
        }
        entry.recalculateTotals()
        return entry
    }

    private static func mapSetType(_ raw: String?) -> SetType {
        guard let normalized = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else {
            return .working
        }
        switch normalized {
        case "warmup", "热身", "热身组":
            return .warmup
        case "dropset", "drop", "递减", "递减组":
            return .dropset
        case "failure", "力竭", "力竭组":
            return .failure
        default:
            return .working
        }
    }
}
