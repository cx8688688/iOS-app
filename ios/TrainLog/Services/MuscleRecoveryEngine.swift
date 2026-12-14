import Foundation

enum MuscleGroup: String, CaseIterable, Identifiable {
    case chest
    case shoulders
    case back
    case legs
    case core

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .chest: return "胸"
        case .shoulders: return "肩"
        case .back: return "背"
        case .legs: return "腿"
        case .core: return "核心"
        }
    }

    var editorialBanner: String {
        switch self {
        case .chest: return "CHEST\nDAY"
        case .shoulders: return "SHOULDER\nARMS"
        case .back: return "BACK\nPULL"
        case .legs: return "LEG\nDAY"
        case .core: return "CORE\nSTRENGTH"
        }
    }
}

struct MuscleRecoveryStatus: Identifiable, Equatable {
    let group: MuscleGroup
    let recoveryPercent: Int
    let hoursSinceLastTrained: Double?

    var id: String { group.id }
}

struct WeeklyTrainingSummary: Equatable {
    let streakDays: Int
    let weeklySessionCount: Int
    let weeklyTotalMinutes: Int
    let dailyMinutes: [Weekday: Int]
    let completedWeekdays: [Weekday: String]
}

enum MuscleRecoveryEngine {
    static func inferGroups(from text: String) -> Set<MuscleGroup> {
        let lower = text.lowercased()
        var result: Set<MuscleGroup> = []

        if containsAny(lower, ["胸", "卧推", "夹胸", "飞鸟", "俯卧撑", "推日", "chest", "bench", "push"]) {
            result.insert(.chest)
        }
        if containsAny(lower, ["肩", "推举", "侧平举", "前平举", "面拉", "shoulder", "press"]) {
            result.insert(.shoulders)
        }
        if containsAny(lower, ["背", "下拉", "划船", "引体", "拉日", "back", "pull", "row", "lat"]) {
            result.insert(.back)
        }
        if containsAny(lower, ["腿", "臀", "深蹲", "硬拉", "倒蹬", "弓箭步", "leg", "squat", "deadlift"]) {
            result.insert(.legs)
        }
        if containsAny(lower, ["腹", "核心", "卷腹", "平板", "死虫", "臀桥", "core", "abs"]) {
            result.insert(.core)
        }
        return result
    }

    static func primaryGroup(for title: String, exercises: [String]) -> MuscleGroup {
        let combined = ([title] + exercises).joined(separator: " ")
        let inferred = inferGroups(from: combined)
        for group in [MuscleGroup.legs, .chest, .back, .shoulders, .core] where inferred.contains(group) {
            return group
        }
        return .chest
    }

    static func evaluateRecovery(
        sessions: [WorkoutSession],
        now: Date = Date()
    ) -> [MuscleRecoveryStatus] {
        var latestHitHours: [MuscleGroup: Double] = [:]

        for session in sessions where session.status == .completed {
            let referenceDate = session.endedAt ?? session.startedAt
            let hoursAgo = now.timeIntervalSince(referenceDate) / 3600.0
            guard (0...168).contains(hoursAgo) else { continue }
            let performed = session.exercises.filter { $0.sets.contains(where: \.isCompleted) }
            guard !performed.isEmpty else { continue }
            let namedGroups = inferGroups(from: performed.map(\.name).joined(separator: " "))
            let groups = namedGroups.isEmpty ? inferGroups(from: session.title) : namedGroups
            for group in groups {
                if let existing = latestHitHours[group] {
                    latestHitHours[group] = min(existing, hoursAgo)
                } else {
                    latestHitHours[group] = hoursAgo
                }
            }
        }

        return MuscleGroup.allCases.map { group in
            guard let hours = latestHitHours[group] else {
                return MuscleRecoveryStatus(group: group, recoveryPercent: 100, hoursSinceLastTrained: nil)
            }
            let fullRecoveryHours: Double = (group == .legs || group == .back) ? 72.0 : 48.0
            let ratio = min(1.0, max(0.2, 0.2 + 0.8 * (hours / fullRecoveryHours)))
            return MuscleRecoveryStatus(
                group: group,
                recoveryPercent: Int((ratio * 100).rounded()),
                hoursSinceLastTrained: hours
            )
        }
    }

    static func recommendedGroupToday(from statuses: [MuscleRecoveryStatus]) -> MuscleGroup {
        let primaryOrder: [MuscleGroup] = [.chest, .back, .legs, .shoulders, .core]
        let sorted = statuses.sorted { lhs, rhs in
            if lhs.recoveryPercent != rhs.recoveryPercent {
                return lhs.recoveryPercent > rhs.recoveryPercent
            }
            let lIdx = primaryOrder.firstIndex(of: lhs.group) ?? 99
            let rIdx = primaryOrder.firstIndex(of: rhs.group) ?? 99
            return lIdx < rIdx
        }
        return sorted.first?.group ?? .chest
    }

    static func summarizeCurrentWeek(
        sessions: [WorkoutSession],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> WeeklyTrainingSummary {
        let todayWeekday = Weekday.from(date: now, calendar: calendar)
        let todayStart = calendar.startOfDay(for: now)
        let mondayOffset = -(todayWeekday.rawValue - 1)
        let mondayStart = calendar.date(byAdding: .day, value: mondayOffset, to: todayStart) ?? todayStart
        let nextMondayStart = calendar.date(byAdding: .day, value: 7, to: mondayStart) ?? now

        var dailyMinutes: [Weekday: Int] = [:]
        var completedWeekdays: [Weekday: String] = [:]
        var weekCount = 0
        var totalMin = 0

        let completed = sessions.filter {
            $0.status == .completed && $0.startedAt <= now &&
            $0.exercises.contains { $0.sets.contains(where: \.isCompleted) }
        }

        for session in completed {
            if session.startedAt >= mondayStart && session.startedAt < nextMondayStart {
                weekCount += 1
                let day = Weekday.from(date: session.startedAt, calendar: calendar)
                let end = session.endedAt ?? session.startedAt
                let mins = max(0, Int(round(end.timeIntervalSince(session.startedAt) / 60.0)))
                dailyMinutes[day, default: 0] += mins
                totalMin += mins
                if completedWeekdays[day] == nil {
                    completedWeekdays[day] = shortTitle(session.title)
                }
            }
        }

        let streak = computeStreakDays(completedSessions: completed, now: now, calendar: calendar)

        return WeeklyTrainingSummary(
            streakDays: streak,
            weeklySessionCount: weekCount,
            weeklyTotalMinutes: totalMin,
            dailyMinutes: dailyMinutes,
            completedWeekdays: completedWeekdays
        )
    }

    private static func computeStreakDays(
        completedSessions: [WorkoutSession],
        now: Date,
        calendar: Calendar
    ) -> Int {
        let daySet = Set(completedSessions.map { calendar.startOfDay(for: $0.startedAt) })
        guard !daySet.isEmpty else { return 0 }

        var cursor = calendar.startOfDay(for: now)
        if !daySet.contains(cursor),
           let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor),
           daySet.contains(yesterday) {
            cursor = yesterday
        }

        var streak = 0
        while daySet.contains(cursor) {
            streak += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return streak
    }

    private static func shortTitle(_ title: String) -> String {
        let cleaned = title.replacingOccurrences(of: "训练", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.count <= 4 { return cleaned }
        return String(cleaned.prefix(4))
    }

    private static func containsAny(_ text: String, _ keywords: [String]) -> Bool {
        keywords.contains { text.contains($0) }
    }
}
