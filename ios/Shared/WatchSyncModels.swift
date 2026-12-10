import Foundation

enum WatchSetType: String, Codable, CaseIterable, Identifiable {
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

    func next() -> WatchSetType {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .working }
        return all[(idx + 1) % all.count]
    }
}

struct WatchSetSnapshot: Codable, Equatable, Identifiable {
    let id: UUID
    var order: Int
    var type: WatchSetType
    var weightKg: Double?
    var reps: Int?
    var isCompleted: Bool
}

struct WatchExerciseSnapshot: Codable, Equatable, Identifiable {
    let id: UUID
    var order: Int
    var name: String
    var defaultRestSeconds: Int
    var sets: [WatchSetSnapshot]
}

struct WatchSessionSnapshot: Codable, Equatable {
    let sessionId: UUID
    var title: String
    var startedAt: Date
    var exercises: [WatchExerciseSnapshot]
    var restEndDate: Date?
    var updatedAt: Date

    var firstIncompletePointer: (exerciseIndex: Int, setIndex: Int)? {
        for (exIdx, exercise) in exercises.enumerated() {
            for (setIdx, set) in exercise.sets.enumerated() where !set.isCompleted {
                return (exIdx, setIdx)
            }
        }
        return nil
    }
}

struct WatchTemplateSummary: Codable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let exerciseCount: Int
    let workingSetCount: Int
    let warmupSetCount: Int
    var exercises: [WatchExerciseSnapshot] = []
}

struct WatchContextEnvelope: Codable, Equatable {
    var activeSession: WatchSessionSnapshot?
    var templates: [WatchTemplateSummary]
    var sentAt: Date
}

enum WatchActionCommand: Codable, Equatable {
    case completeSet(
        sessionId: UUID,
        exerciseId: UUID,
        setId: UUID,
        weightKg: Double?,
        reps: Int?,
        type: WatchSetType
    )
    case addSet(sessionId: UUID, exerciseId: UUID)
    case startTemplate(templateId: UUID)
    case finishSession(sessionId: UUID)
    case syncCompletedSession(WatchSessionSnapshot)
}

enum WatchSyncCodec {
    static let envelopeKey = "trainlog.watch.envelope"
    static let commandKey = "trainlog.watch.command"

    private static var encoder: JSONEncoder {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        return enc
    }

    private static var decoder: JSONDecoder {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return dec
    }

    static func encodeEnvelope(_ envelope: WatchContextEnvelope) throws -> [String: Any] {
        let data = try encoder.encode(envelope)
        return [envelopeKey: data]
    }

    static func decodeEnvelope(from dictionary: [String: Any]) -> WatchContextEnvelope? {
        guard let data = dictionary[envelopeKey] as? Data else { return nil }
        return try? decoder.decode(WatchContextEnvelope.self, from: data)
    }

    static func encodeCommand(_ command: WatchActionCommand) throws -> [String: Any] {
        let data = try encoder.encode(command)
        return [commandKey: data]
    }

    static func decodeCommand(from dictionary: [String: Any]) -> WatchActionCommand? {
        guard let data = dictionary[commandKey] as? Data else { return nil }
        return try? decoder.decode(WatchActionCommand.self, from: data)
    }
}
