import Foundation
import SwiftData

struct SessionStats: Equatable {
    let workingVolumeKg: Double
    let completedWorkingSets: Int
    let completedWarmupSets: Int
    let totalCompletedSets: Int
    let incompleteSets: Int
}

struct NextSetInfo: Equatable {
    let exerciseName: String
    let setType: SetType
    let weightKg: Double?
    let reps: Int?
}

enum WorkoutEngine {
    static func startSession(from template: WorkoutTemplate, now: Date = Date()) -> WorkoutSession {
        let session = WorkoutSession(
            templateId: template.id,
            title: template.name,
            startedAt: now,
            status: .inProgress,
            notes: template.notes
        )

        let copiedExercises: [ExerciseEntry] = template.sortedExercises.enumerated().map { exIndex, templateEx in
            let entry = ExerciseEntry(
                order: exIndex,
                name: templateEx.name,
                defaultRestSeconds: templateEx.defaultRestSeconds,
                notes: templateEx.notes
            )

            let copiedSets: [SetEntry] = templateEx.sortedSets.enumerated().map { setIndex, templateSet in
                SetEntry(
                    order: setIndex,
                    type: templateSet.type,
                    weightKg: templateSet.targetWeightKg,
                    reps: templateSet.targetReps,
                    restSeconds: templateEx.defaultRestSeconds,
                    isCompleted: false
                )
            }
            entry.sets = copiedSets
            return entry
        }

        session.exercises = copiedExercises
        return session
    }

    static func createBlankSession(title: String = "自由训练", now: Date = Date()) -> WorkoutSession {
        WorkoutSession(
            templateId: nil,
            title: title,
            startedAt: now,
            status: .inProgress
        )
    }

    static func addSet(to exercise: ExerciseEntry) -> SetEntry {
        let existing = exercise.sortedSets
        let last = existing.last
        let newSet = SetEntry(
            order: existing.count,
            type: last?.type ?? .working,
            weightKg: last?.weightKg,
            reps: last?.reps,
            restSeconds: exercise.defaultRestSeconds,
            isCompleted: false
        )

        exercise.sets.append(newSet)
        return newSet
    }

    static func reindexSets(in exercise: ExerciseEntry) {
        for (index, set) in exercise.sortedSets.enumerated() {
            set.order = index
        }
    }

    static func reindexExercises(in session: WorkoutSession) {
        for (index, exercise) in session.sortedExercises.enumerated() {
            exercise.order = index
        }
    }

    static func calculateStats(for session: WorkoutSession) -> SessionStats {
        var volume: Double = 0
        var workingSets = 0
        var warmupSets = 0
        var completedTotal = 0
        var incomplete = 0

        for exercise in session.sortedExercises {
            for set in exercise.sortedSets {
                if set.isCompleted {
                    completedTotal += 1
                    if set.type.countsTowardWorkingVolume {
                        workingSets += 1
                        if let weight = set.weightKg, let reps = set.reps, weight >= 0, reps >= 0 {
                            volume += weight * Double(reps)
                        }
                    } else {
                        warmupSets += 1
                    }
                } else {
                    incomplete += 1
                }
            }
        }

        return SessionStats(
            workingVolumeKg: volume,
            completedWorkingSets: workingSets,
            completedWarmupSets: warmupSets,
            totalCompletedSets: completedTotal,
            incompleteSets: incomplete
        )
    }

    static func hasChanges(session: WorkoutSession, comparedTo template: WorkoutTemplate) -> Bool {
        let sessionExercises = session.sortedExercises
        let templateExercises = template.sortedExercises

        guard sessionExercises.count == templateExercises.count else {
            return true
        }

        for (sEx, tEx) in zip(sessionExercises, templateExercises) {
            if sEx.name.trimmingCharacters(in: .whitespacesAndNewlines) != tEx.name.trimmingCharacters(in: .whitespacesAndNewlines) {
                return true
            }
            if sEx.defaultRestSeconds != tEx.defaultRestSeconds {
                return true
            }

            let sSets = sEx.sortedSets
            let tSets = tEx.sortedSets
            guard sSets.count == tSets.count else {
                return true
            }

            for (sSet, tSet) in zip(sSets, tSets) {
                if sSet.type != tSet.type {
                    return true
                }
                if !weightsEqual(sSet.weightKg, tSet.targetWeightKg) {
                    return true
                }
                if sSet.reps != tSet.targetReps {
                    return true
                }
            }
        }

        return false
    }

    static func applySessionChanges(
        _ session: WorkoutSession,
        to template: WorkoutTemplate,
        modelContext: ModelContext? = nil,
        now: Date = Date()
    ) {
        if let context = modelContext {
            for oldExercise in template.exercises {
                context.delete(oldExercise)
            }
        }
        template.exercises.removeAll()

        let updatedExercises: [TemplateExercise] = session.sortedExercises.enumerated().map { exIndex, sEx in
            let tEx = TemplateExercise(
                order: exIndex,
                name: sEx.name,
                defaultRestSeconds: sEx.defaultRestSeconds,
                notes: sEx.notes
            )

            let updatedSets: [TemplateSet] = sEx.sortedSets.enumerated().map { setIndex, sSet in
                TemplateSet(
                    order: setIndex,
                    type: sSet.type,
                    targetWeightKg: sSet.weightKg,
                    targetReps: sSet.reps
                )
            }
            tEx.sets = updatedSets
            return tEx
        }

        template.exercises = updatedExercises
        template.updatedAt = now
    }

    @MainActor
    static func finish(
        _ session: WorkoutSession, discardIncompleteSets: Bool,
        update template: WorkoutTemplate?, in context: ModelContext, now: Date = Date()
    ) throws {
        guard session.modelContext === context, !session.isDeleted else { throw FinishError.missingSession }
        guard session.status == .inProgress else { return }
        if let template {
            guard template.id == session.templateId, template.modelContext === context,
                  !template.isDeleted, !session.exercises.isEmpty,
                  session.exercises.allSatisfy({ !$0.sets.isEmpty }) else {
                throw FinishError.invalidTemplate
            }
        }
        try RecordStore.commit(in: context) {
            if let template {
                applySessionChanges(session, to: template, modelContext: context, now: now)
            }
            if discardIncompleteSets {
                for exercise in session.sortedExercises {
                    let incomplete = exercise.sets.filter { !$0.isCompleted }
                    exercise.sets.removeAll { !$0.isCompleted }
                    for set in incomplete { context.delete(set) }
                    WorkoutEngine.reindexSets(in: exercise)
                }
            }
            session.endedAt = max(session.startedAt, now)
            session.status = .completed
        }
    }

    enum FinishError: LocalizedError {
        case invalidTemplate
        case missingSession

        var errorDescription: String? {
            switch self {
            case .invalidTemplate: return "请检查模板和各动作的组数，或关闭模板更新后重试。"
            case .missingSession: return "找不到本次训练，请返回主页查看记录。"
            }
        }
    }

    static func nextIncompleteSet(in session: WorkoutSession) -> NextSetInfo? {
        for exercise in session.sortedExercises {
            for set in exercise.sortedSets where !set.isCompleted {
                return NextSetInfo(
                    exerciseName: exercise.name,
                    setType: set.type,
                    weightKg: set.weightKg,
                    reps: set.reps
                )
            }
        }
        return nil
    }

    static func sampleTemplates() -> [WorkoutTemplate] {
        let push = WorkoutTemplate(name: "胸肩三头（推日）", notes: "热身组充分激活肩袖")
        let bench = TemplateExercise(order: 0, name: "杠铃平板卧推", defaultRestSeconds: 120)

        bench.sets = [
            makeTemplateSet(order: 0, type: .warmup, weight: 20, reps: 15),
            makeTemplateSet(order: 1, type: .warmup, weight: 40, reps: 8),
            makeTemplateSet(order: 2, type: .working, weight: 60, reps: 8),
            makeTemplateSet(order: 3, type: .working, weight: 60, reps: 8),
            makeTemplateSet(order: 4, type: .working, weight: 60, reps: 8)
        ]

        let incline = TemplateExercise(order: 1, name: "上斜哑铃卧推", defaultRestSeconds: 90)

        incline.sets = [
            makeTemplateSet(order: 0, type: .warmup, weight: 15, reps: 10),
            makeTemplateSet(order: 1, type: .working, weight: 22.5, reps: 10),
            makeTemplateSet(order: 2, type: .working, weight: 22.5, reps: 10),
            makeTemplateSet(order: 3, type: .dropset, weight: 17.5, reps: 12)
        ]
        push.exercises = [bench, incline]

        let pull = WorkoutTemplate(name: "背二头（拉日）", notes: "专注背部收缩")
        let latPulldown = TemplateExercise(order: 0, name: "高位下拉", defaultRestSeconds: 90)

        latPulldown.sets = [
            makeTemplateSet(order: 0, type: .warmup, weight: 30, reps: 12),
            makeTemplateSet(order: 1, type: .working, weight: 50, reps: 10),
            makeTemplateSet(order: 2, type: .working, weight: 50, reps: 10),
            makeTemplateSet(order: 3, type: .working, weight: 50, reps: 10)
        ]
        pull.exercises = [latPulldown]

        return [push, pull]
    }

    private static func makeTemplateSet(
        order: Int,
        type: SetType,
        weight: Double?,
        reps: Int?
    ) -> TemplateSet {
        TemplateSet(order: order, type: type, targetWeightKg: weight, targetReps: reps)
    }

    private static func weightsEqual(_ lhs: Double?, _ rhs: Double?) -> Bool {
        switch (lhs, rhs) {
        case (nil, nil):
            return true
        case let (l?, r?):
            return abs(l - r) < 0.001
        default:
            return false
        }
    }
}
