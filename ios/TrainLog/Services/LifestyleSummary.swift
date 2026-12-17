import Foundation

enum LifestyleSummary {
    struct Night {
        let hours: Double
        let onset: Double
    }

    struct Beat {
        let date: Date
        let bpm: Double
        var end: Date? = nil
    }

    struct Workout {
        let window: DateInterval
        let strength: Bool
        var pauses: [DateInterval] = []
        var readings: [Beat] = []
        var zoneTimes: (low: TimeInterval, high: TimeInterval)?
    }

    static func nights(
        intervals: [DateInterval], through date: Date, count: Int, calendar: Calendar = .current
    ) -> [Date: Night] {
        var result = [Date: Night]()
        for (day, window) in HealthSummary.sleepWindows(through: date, count: count, calendar: calendar) {
            let night = intervals.filter { $0.start < window.end && $0.end > window.start && $0.duration > 0 }
            guard let hours = HealthSummary.sleepHours(night, in: window),
                  let first = night.map(\.start).min() else { continue }
            let start = max(window.start, first)
            let minute = calendar.component(.hour, from: start) * 60 + calendar.component(.minute, from: start)
            result[day] = Night(hours: hours, onset: Double((minute + 6 * 60) % 1440))
        }
        return result
    }

    static func daily(
        sleep: [Date: Night], pulse: [Date: Double], steps: [Date: Double], on day: LocalDay
    ) -> [LifestyleMetric: LifestyleReading] {
        var result = [LifestyleMetric: LifestyleReading]()
        func average(_ metric: LifestyleMetric, _ values: [Double]) {
            let usable = values.filter(metric.range.contains)
            guard !usable.isEmpty else { return }
            let mean = usable.reduce(0, +) / Double(usable.count)
            result[metric] = LifestyleReading(
                value: metric == .steps ? mean.rounded() : rounded(mean),
                source: .health, date: day, days: usable.count
            )
        }
        average(.pulse, Array(pulse.values))
        average(.steps, Array(steps.values))
        average(.sleep, sleep.values.map(\.hours))
        let onsets = sleep.values.filter { $0.hours >= 2 }.map(\.onset)
        if onsets.count >= 3 {
            let mean = onsets.reduce(0, +) / Double(onsets.count)
            let variance = onsets.reduce(0.0) { $0 + ($1 - mean) * ($1 - mean) } / Double(onsets.count)
            result[.regularity] = LifestyleReading(
                value: rounded(sqrt(variance)), source: .health, date: day, days: onsets.count
            )
        }
        return result
    }

    static func week(before date: Date, calendar: Calendar = .current) -> DateInterval? {
        let end = calendar.startOfDay(for: date)
        guard let start = calendar.date(byAdding: .day, value: -7, to: end) else { return nil }
        return DateInterval(start: start, end: end)
    }

    static func recordedZones(
        _ seconds: [TimeInterval], for workout: Workout, in week: DateInterval, overlapping: Bool
    ) -> (low: TimeInterval, high: TimeInterval)? {
        guard !workout.strength, !overlapping, week.start <= workout.window.start, workout.window.end <= week.end,
              seconds.count == 5, seconds.allSatisfy({ $0.isFinite && $0 >= 0 }) else { return nil }
        let total = seconds.reduce(0, +)
        let available = active(workout, in: week).reduce(0.0) { $0 + $1.duration }
        guard total > 0, total <= available + 0.001 else { return nil }
        return (seconds.prefix(3).reduce(0, +), seconds.suffix(2).reduce(0, +))
    }

    static func training(
        workouts: [Workout], localStrength: [DateInterval], age: Int, in week: DateInterval, on day: LocalDay
    ) -> [LifestyleMetric: LifestyleReading] {
        var result = [LifestyleMetric: LifestyleReading]()
        let lifting = workouts.filter(\.strength)
        let apple = lifting.flatMap { active($0, in: week) }
        let local = localStrength.compactMap { $0.intersection(with: week) }
            .flatMap { subtract(lifting.map(\.window), from: $0) }
        let strength = merged(apple + local)
        let seconds = strength.reduce(0) { $0 + $1.duration }
        if seconds >= 60 {
            let source: LifestyleReading.Source = apple.isEmpty ? .vigor : (local.isEmpty ? .health : .combined)
            result[.strength] = LifestyleReading(value: rounded(seconds / 60), source: source, date: day)
        }

        guard FitnessCheck.ages.contains(age) else { return result }
        let boundary = 0.8 * (208 - 0.7 * Double(age))
        var low = 0.0
        var high = 0.0
        var segments = [(interval: DateInterval, high: Bool)]()
        for workout in workouts where !workout.strength {
            if let recorded = workout.zoneTimes {
                low += recorded.low
                high += recorded.high
                continue
            }
            let windows = active(workout, in: week).flatMap { subtract(strength, from: $0) }
            let beats = workout.readings.sorted { $0.date < $1.date }
            for beat in beats where (25...250).contains(beat.bpm) {
                guard let end = beat.end, end > beat.date else { continue }
                let measured = DateInterval(start: beat.date, end: end)
                for window in windows {
                    if let part = window.intersection(with: measured), part.duration > 0 {
                        segments.append((part, beat.bpm >= boundary))
                    }
                }
            }
            for (current, next) in zip(beats, beats.dropFirst()) {
                let gap = next.date.timeIntervalSince(current.date)
                guard gap > 0, gap <= 30, (25...250).contains(current.bpm), (25...250).contains(next.bpm),
                      windows.contains(where: { $0.start <= current.date && next.date <= $0.end }) else { continue }
                segments.append((DateInterval(start: current.date, end: next.date), current.bpm >= boundary))
            }
        }
        let usesRecorded = low + high > 0
        var end = week.start
        for part in segments.sorted(by: { a, b in
            a.interval.start == b.interval.start ? a.interval.end < b.interval.end : a.interval.start < b.interval.start
        }) where part.interval.end > end {
            let interval = part.interval.end.timeIntervalSince(max(end, part.interval.start))
            if part.high { high += interval } else { low += interval }
            end = part.interval.end
        }
        if low + high >= 60 {
            let source: LifestyleReading.Source = usesRecorded
                ? (segments.isEmpty ? .recordedZones : .mixedZones) : .estimatedZones
            result[.lowZone] = LifestyleReading(value: rounded(low / 60), source: source, date: day)
            result[.highZone] = LifestyleReading(value: rounded(high / 60), source: source, date: day)
        }
        return result
    }

    private static func active(_ workout: Workout, in week: DateInterval) -> [DateInterval] {
        guard let span = workout.window.intersection(with: week) else { return [] }
        return subtract(workout.pauses, from: span)
    }

    private static func subtract(_ exclusions: [DateInterval], from span: DateInterval) -> [DateInterval] {
        var start = span.start
        var output: [DateInterval] = []
        for item in exclusions.sorted(by: { $0.start < $1.start }) where item.end > start && item.start < span.end {
            if item.start > start { output.append(DateInterval(start: start, end: item.start)) }
            start = max(start, item.end)
            if start >= span.end { break }
        }
        if start < span.end { output.append(DateInterval(start: start, end: span.end)) }
        return output
    }

    private static func merged(_ intervals: [DateInterval]) -> [DateInterval] {
        var output = [DateInterval]()
        for item in intervals.sorted(by: { $0.start < $1.start }) {
            if let prior = output.last, prior.end >= item.start {
                output[output.count - 1] = DateInterval(start: prior.start, end: max(prior.end, item.end))
            } else {
                output.append(item)
            }
        }
        return output
    }

    static func rounded(_ value: Double) -> Double { (value * 10).rounded() / 10 }
}
