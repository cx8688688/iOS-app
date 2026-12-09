import Foundation
import SwiftData
import SwiftUI

enum SetType: String, Codable, CaseIterable, Identifiable {
    case warmup
    case working
    case dropset
    case failure

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .warmup: return "热"
        case .working: return "正"
        case .dropset: return "减"
        case .failure: return "竭"
        }
    }

    var displayName: String {
        switch self {
        case .warmup: return "热身组"
        case .working: return "正式组"
        case .dropset: return "递减组"
        case .failure: return "力竭组"
        }
    }

    var accentColor: Color {
        switch self {
        case .warmup: return AppTheme.warmupAmber
        case .working: return AppTheme.workingBlue
        case .dropset: return AppTheme.dropsetPurple
        case .failure: return AppTheme.failureRed
        }
    }

    var countsTowardWorkingVolume: Bool {
        self != .warmup
    }

    func next() -> SetType {
        let all = Self.allCases
        guard let index = all.firstIndex(of: self) else { return .working }
        return all[(index + 1) % all.count]
    }
}

enum SessionStatus: String, Codable {
    case inProgress
    case completed
}

@Model
final class WorkoutTemplate {
    var id: UUID
    var name: String
    var notes: String
    var createdAt: Date
    var updatedAt: Date

    @Relationship(deleteRule: .cascade, inverse: \TemplateExercise.template)
    var exercises: [TemplateExercise]

    init(
        id: UUID = UUID(),
        name: String,
        notes: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        exercises: [TemplateExercise] = []
    ) {
        self.id = id
        self.name = name
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.exercises = exercises
    }

    var sortedExercises: [TemplateExercise] {
        exercises.sorted { $0.order < $1.order }
    }
}

@Model
final class TemplateExercise {
    var id: UUID
    var order: Int
    var name: String
    var defaultRestSeconds: Int
    var notes: String

    var template: WorkoutTemplate?

    @Relationship(deleteRule: .cascade, inverse: \TemplateSet.exercise)
    var sets: [TemplateSet]

    init(
        id: UUID = UUID(),
        order: Int,
        name: String,
        defaultRestSeconds: Int = 90,
        notes: String = "",
        sets: [TemplateSet] = []
    ) {
        self.id = id
        self.order = order
        self.name = name
        self.defaultRestSeconds = defaultRestSeconds
        self.notes = notes
        self.sets = sets
    }

    var sortedSets: [TemplateSet] {
        sets.sorted { $0.order < $1.order }
    }
}

@Model
final class TemplateSet {
    var id: UUID
    var order: Int
    var typeRaw: String
    var targetWeightKg: Double?
    var targetReps: Int?

    var exercise: TemplateExercise?

    init(
        id: UUID = UUID(),
        order: Int,
        type: SetType = .working,
        targetWeightKg: Double? = nil,
        targetReps: Int? = nil
    ) {
        self.id = id
        self.order = order
        self.typeRaw = type.rawValue
        self.targetWeightKg = targetWeightKg
        self.targetReps = targetReps
    }

    var type: SetType {
        get { SetType(rawValue: typeRaw) ?? .working }
        set { typeRaw = newValue.rawValue }
    }
}

@Model
final class WorkoutSession {
    var id: UUID
    var templateId: UUID?
    var title: String
    var startedAt: Date
    var endedAt: Date?
    var statusRaw: String
    var notes: String

    @Relationship(deleteRule: .cascade, inverse: \ExerciseEntry.session)
    var exercises: [ExerciseEntry]

    init(
        id: UUID = UUID(),
        templateId: UUID? = nil,
        title: String,
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        status: SessionStatus = .inProgress,
        notes: String = "",
        exercises: [ExerciseEntry] = []
    ) {
        self.id = id
        self.templateId = templateId
        self.title = title
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.statusRaw = status.rawValue
        self.notes = notes
        self.exercises = exercises
    }

    var status: SessionStatus {
        get { SessionStatus(rawValue: statusRaw) ?? .inProgress }
        set { statusRaw = newValue.rawValue }
    }

    var sortedExercises: [ExerciseEntry] {
        exercises.sorted { $0.order < $1.order }
    }
}

@Model
final class ExerciseEntry {
    var id: UUID
    var order: Int
    var name: String
    var defaultRestSeconds: Int
    var notes: String

    var session: WorkoutSession?

    @Relationship(deleteRule: .cascade, inverse: \SetEntry.exercise)
    var sets: [SetEntry]

    init(
        id: UUID = UUID(),
        order: Int,
        name: String,
        defaultRestSeconds: Int = 90,
        notes: String = "",
        sets: [SetEntry] = []
    ) {
        self.id = id
        self.order = order
        self.name = name
        self.defaultRestSeconds = defaultRestSeconds
        self.notes = notes
        self.sets = sets
    }

    var sortedSets: [SetEntry] {
        sets.sorted { $0.order < $1.order }
    }
}

@Model
final class SetEntry {
    var id: UUID
    var order: Int
    var typeRaw: String
    var weightKg: Double?
    var reps: Int?
    var restSeconds: Int?
    var isCompleted: Bool
    var completedAt: Date?

    var exercise: ExerciseEntry?

    init(
        id: UUID = UUID(),
        order: Int,
        type: SetType = .working,
        weightKg: Double? = nil,
        reps: Int? = nil,
        restSeconds: Int? = nil,
        isCompleted: Bool = false,
        completedAt: Date? = nil
    ) {
        self.id = id
        self.order = order
        self.typeRaw = type.rawValue
        self.weightKg = weightKg
        self.reps = reps
        self.restSeconds = restSeconds
        self.isCompleted = isCompleted
        self.completedAt = completedAt
    }

    var type: SetType {
        get { SetType(rawValue: typeRaw) ?? .working }
        set { typeRaw = newValue.rawValue }
    }
}
