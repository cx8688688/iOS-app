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
            entry.session = session

            let copiedSets: [SetEntry] = templateEx.sortedSets.enumerated().map { setIndex, templateSet in
                let setEntry = SetEntry(
                    order: setIndex,
                    type: templateSet.type,
                    weightKg: templateSet.targetWeightKg,
                    reps: templateSet.targetReps,
                    restSeconds: templateEx.defaultRestSeconds,
                    isCompleted: false
                )
                setEntry.exercise = entry
                return setEntry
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
        newSet.exercise = exercise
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
            tEx.template = template

            let updatedSets: [TemplateSet] = sEx.sortedSets.enumerated().map { setIndex, sSet in
                let tSet = TemplateSet(
                    order: setIndex,
                    type: sSet.type,
                    targetWeightKg: sSet.weightKg,
                    targetReps: sSet.reps
                )
                tSet.exercise = tEx
                return tSet
            }
            tEx.sets = updatedSets
            return tEx
        }

        template.exercises = updatedExercises
        template.updatedAt = now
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
        bench.template = push
        bench.sets = [
            makeTemplateSet(order: 0, type: .warmup, weight: 20, reps: 15, exercise: bench),
            makeTemplateSet(order: 1, type: .warmup, weight: 40, reps: 8, exercise: bench),
            makeTemplateSet(order: 2, type: .working, weight: 60, reps: 8, exercise: bench),
            makeTemplateSet(order: 3, type: .working, weight: 60, reps: 8, exercise: bench),
            makeTemplateSet(order: 4, type: .working, weight: 60, reps: 8, exercise: bench)
        ]

        let incline = TemplateExercise(order: 1, name: "上斜哑铃卧推", defaultRestSeconds: 90)
        incline.template = push
        incline.sets = [
            makeTemplateSet(order: 0, type: .warmup, weight: 15, reps: 10, exercise: incline),
            makeTemplateSet(order: 1, type: .working, weight: 22.5, reps: 10, exercise: incline),
            makeTemplateSet(order: 2, type: .working, weight: 22.5, reps: 10, exercise: incline),
            makeTemplateSet(order: 3, type: .dropset, weight: 17.5, reps: 12, exercise: incline)
        ]
        push.exercises = [bench, incline]

        let pull = WorkoutTemplate(name: "背二头（拉日）", notes: "专注背部收缩")
        let latPulldown = TemplateExercise(order: 0, name: "高位下拉", defaultRestSeconds: 90)
        latPulldown.template = pull
        latPulldown.sets = [
            makeTemplateSet(order: 0, type: .warmup, weight: 30, reps: 12, exercise: latPulldown),
            makeTemplateSet(order: 1, type: .working, weight: 50, reps: 10, exercise: latPulldown),
            makeTemplateSet(order: 2, type: .working, weight: 50, reps: 10, exercise: latPulldown),
            makeTemplateSet(order: 3, type: .working, weight: 50, reps: 10, exercise: latPulldown)
        ]
        pull.exercises = [latPulldown]

        return [push, pull]
    }

    private static func makeTemplateSet(
        order: Int,
        type: SetType,
        weight: Double?,
        reps: Int?,
        exercise: TemplateExercise
    ) -> TemplateSet {
        let set = TemplateSet(order: order, type: type, targetWeightKg: weight, targetReps: reps)
        set.exercise = exercise
        return set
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
