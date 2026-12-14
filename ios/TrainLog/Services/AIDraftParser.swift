import Foundation

enum AIDraftParser {
    private struct RawWorkoutPayload: Decodable {
        let title: String?
        let exercises: [RawTemplateExercise]?
        let notes: String?
        let uncertainties: [String]?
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

        let exercises = try parseExercises(rawExercises).map {
            WorkoutDraftExercise(name: $0.name, notes: $0.notes, sets: $0.sets)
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

        let exercises = try parseExercises(rawExercises)

        let templateName = (decoded.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return TemplateDraft(
            name: templateName.isEmpty ? "AI 训练模板" : templateName,
            notes: (decoded.notes ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            exercises: exercises,
            uncertainties: (decoded.uncertainties ?? []).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty },
            rawInput: rawInput
        )
    }

    private static func parseExercises(_ raw: [RawTemplateExercise]) throws -> [TemplateDraftExercise] {
        try raw.map { exercise in
            let name = (exercise.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { throw AIError.invalidResponse("存在空动作名称") }
            guard let rows = exercise.sets, !rows.isEmpty else {
                throw AIError.invalidResponse("动作「\(name)」缺少组数据")
            }
            let rest = exercise.default_rest_seconds ?? 90
            guard (0...600).contains(rest) else {
                throw AIError.invalidResponse("动作「\(name)」的休息时间应为 0 到 600 秒")
            }
            let sets = try rows.map { row -> WorkoutDraftSet in
                if let weight = row.weight_kg, !isValidNumber(weight) {
                    throw AIError.invalidResponse("动作「\(name)」存在非法重量")
                }
                if let reps = row.reps, reps < 0 || reps > Int32.max {
                    throw AIError.invalidResponse("动作「\(name)」存在非法次数")
                }
                return WorkoutDraftSet(type: try mapSetType(row.type), weightKg: row.weight_kg, reps: row.reps)
            }
            return TemplateDraftExercise(
                name: name, defaultRestSeconds: rest,
                notes: (exercise.notes ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                sets: sets
            )
        }
    }

    static func isValidNumber(_ value: Double) -> Bool {
        value.isFinite && value >= 0 && value <= Double(Int32.max)
    }

    static func makeWorkoutTemplate(from draft: TemplateDraft, now: Date = Date()) -> WorkoutTemplate {
        let template = WorkoutTemplate(
            name: draft.name.isEmpty ? "AI 训练模板" : draft.name,
            notes: [draft.notes, draft.rawInput.isEmpty ? "" : "原文：\(draft.rawInput)"]
                .filter { !$0.isEmpty }.joined(separator: "\n\n"),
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

    static func parseWeeklyPlanDraft(
        from content: String, rawInput: String, expectedTrainingDays: Int? = nil
    ) throws -> WeeklyPlanDraft {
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
            guard let number = rawDay.weekday, let weekday = Weekday(rawValue: number) else {
                throw AIError.invalidResponse("星期编号应为 1 到 7")
            }
            guard mappedByDay[weekday] == nil else {
                throw AIError.invalidResponse("\(weekday.fullLabel)出现多次，请重新生成")
            }
            guard let isRest = rawDay.is_rest_day else {
                throw AIError.invalidResponse("\(weekday.fullLabel)未注明是否休息")
            }
            let exercises = rawDay.exercises ?? []
            guard isRest == exercises.isEmpty else {
                throw AIError.invalidResponse("\(weekday.fullLabel)的训练安排与休息标记不一致")
            }
            let label = (rawDay.label ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let title = label.isEmpty ? (isRest ? "休息日" : "\(weekday.fullLabel)训练") : label
            let template = isRest ? nil : TemplateDraft(
                name: title, notes: decoded.goal_summary ?? "",
                exercises: try parseExercises(exercises), uncertainties: [], rawInput: ""
            )
            mappedByDay[weekday] = WeeklyPlanDayDraft(
                weekday: weekday, isRestDay: isRest, label: title, templateDraft: template
            )
        }

        if let expectedTrainingDays {
            guard mappedByDay.count == Weekday.allCases.count else {
                throw AIError.invalidResponse("未返回完整的七天计划，请重新生成")
            }
            let actual = mappedByDay.values.filter { !$0.isRestDay }.count
            guard actual == expectedTrainingDays else {
                throw AIError.invalidResponse("要求每周练 \(expectedTrainingDays) 天，AI 返回了 \(actual) 个训练日。请调整要求或重新生成。")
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
            rawInput: rawInput,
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
        plan.sourceText = draft.rawInput
        plan.dietAdvice = draft.dietAdvice
        var createdTemplates: [WorkoutTemplate] = []
        var planItems: [WeeklyPlanItem] = []

        for dayDraft in draft.days {
            if !dayDraft.isRestDay, let tplDraft = dayDraft.templateDraft {
                let template = makeWorkoutTemplate(from: tplDraft, now: now)
                template.name = dayDraft.label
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
            guard let kcal = rawItem.kcal, isValidNumber(kcal) else {
                throw AIError.invalidResponse("食物「\(name)」的热量数值无效")
            }
            if let p = rawItem.protein_g, !isValidNumber(p) {
                throw AIError.invalidResponse("食物「\(name)」蛋白质数值无效")
            }
            if let c = rawItem.carbs_g, !isValidNumber(c) {
                throw AIError.invalidResponse("食物「\(name)」碳水数值无效")
            }
            if let f = rawItem.fat_g, !isValidNumber(f) {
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

        guard let mealType = MealType(rawValue: (decoded.meal_type ?? "").lowercased()) else {
            throw AIError.invalidResponse("餐次缺失或无法识别，请补充餐次后重试")
        }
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

    private static func mapSetType(_ raw: String?) throws -> SetType {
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
        case "working", "正式", "正式组":
            return .working
        default:
            throw AIError.invalidResponse("组类型无法识别，请核对热身、正式、递减或力竭组")
        }
    }
}
