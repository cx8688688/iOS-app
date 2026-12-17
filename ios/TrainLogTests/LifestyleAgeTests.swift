import XCTest
@testable import TrainLog

final class LifestyleAgeTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func start(_ n: Int) -> Date {
        calendar.date(from: DateComponents(year: 2025, month: 1, day: n, hour: 12))!
    }

    private func day(_ n: Int) -> LocalDay { LocalDay(start(n), calendar: calendar) }

    private func check(
        _ values: [LifestyleMetric: Double], age: Int = 29, date: Int = 10, habit: FitnessHabit? = nil
    ) -> LifestyleCheck {
        LifestyleCheck(
            day: day(date), age: age, sex: .male, heightCm: 180,
            readings: values.mapValues { LifestyleReading(value: $0, source: .manual, date: day(date)) },
            habit: habit
        )
    }

    private var activity: FitnessHabit { FitnessHabit(frequency: .several, halfHour: true, effort: .moderate) }

    func testYoungAdultCanSeeTenthsAndTheSeparateHeartBoundary() throws {
        let item = check([.waist: 81, .pulse: 64], age: 21, habit: activity)
        XCTAssertTrue(item.valid)
        XCTAssertEqual(item.heartCheck?.estimate?.label, "≤25 岁")
        XCTAssertEqual(item.effects.map(\.tenths), [-3, -2, -2])
        XCTAssertEqual(item.delta, -7)
        XCTAssertEqual(item.years, 20.3, accuracy: 0.0001)
        XCTAssertEqual(item.label, "20.3 岁")
        XCTAssertEqual(item.metrics.count, 3)
        let changed = check([.waist: 81, .pulse: 72], age: 21, habit: activity)
        XCTAssertGreaterThan(changed.years, item.years)
        XCTAssertEqual(changed.heartCheck?.estimate?.boundary, .younger)
    }

    func testEveryFactorIsBoundedAndAddsExactlyOnce() {
        var values: [LifestyleMetric: Double] = [
            .sleep: 8, .regularity: 15, .steps: 12000, .lowZone: 150, .highZone: 75,
            .strength: 90, .oxygen: 64.4, .pulse: 60, .waist: 72, .fat: 16
        ]
        let item = check(values, habit: activity)
        XCTAssertTrue(item.valid)
        XCTAssertFalse(item.usesHabit)
        XCTAssertEqual(item.effects.map(\.tenths), [-6, -5, -6, -5, -3, -5, -10, -5, -4, -2])
        XCTAssertEqual(item.metrics.count, 10)
        XCTAssertEqual(item.years, 23.9, accuracy: 0.00001)
        XCTAssertEqual(item.years, check(values).years)
        values[.strength] = 600
        values[.highZone] = 800
        values[.steps] = 40000
        values[.pulse] = 44
        XCTAssertEqual(check(values).delta, item.delta)
        values[.sleep] = 11
        values[.fat] = 2
        values[.waist] = 108
        XCTAssertGreaterThan(check(values).years, item.years)
        XCTAssertEqual(check([.lowZone: 0, .highZone: 0, .pulse: 70]).delta, 0)
        XCTAssertEqual(FitnessAge.referenceOxygen(age: 32, sex: .female), 40)
        XCTAssertEqual(FitnessAge.referenceOxygen(age: 79, sex: .female), 28.3)
    }

    func testMissingSamplesStayMissingAndInvalidInputsCannotBeSaved() throws {
        let base = check([.steps: 5000, .sleep: 6, .regularity: 95])
        XCTAssertTrue(base.valid)
        XCTAssertGreaterThan(base.delta, 0)
        XCTAssertNil(base.heartCheck)
        XCTAssertFalse(check([.steps: 5000, .sleep: 6]).valid)
        XCTAssertFalse(check([.steps: 5000, .strength: 60, .highZone: 20]).valid)
        XCTAssertFalse(check([.steps: 5000, .sleep: 6, .pulse: 90], age: 18).valid)
        XCTAssertFalse(check([.steps: 5000, .sleep: 6, .pulse: 90, .habit: 5]).valid)
        XCTAssertFalse(check([.steps: .infinity, .sleep: 6, .pulse: 65]).valid)
        XCTAssertFalse(check([.lowZone: 7000, .strength: 4000, .sleep: 8]).valid)
        var draft = FitnessDraft(today: day(10))
        XCTAssertTrue(draft.inputs.isEmpty)
        let profile = BodyProfile(confirmed: true)
        draft[.steps] = "5000"
        draft[.sleep] = "6,5"
        draft[.regularity] = "95"
        XCTAssertNil(draft.snapshot(profile: BodyProfile(), day: day(10)))
        XCTAssertTrue(try XCTUnwrap(draft.snapshot(profile: profile, day: day(10))).valid)
        for bad in ["0", "85", "0.99", "80.01", "nan", "0x08", "5.3.4"] {
            draft[.fat] = bad
            XCTAssertNil(draft.snapshot(profile: profile, day: day(10)))
        }
        draft[.fat] = ""
        for bad in ["123.5", "123.01", "200000.01"] {
            draft[.steps] = bad
            XCTAssertTrue(draft.invalid(.steps))
        }
        draft[.steps] = "7000"
        draft[.sleep] = "7.36"
        XCTAssertEqual(draft.snapshot(profile: profile, day: day(10))?.readings[.sleep]?.value, 7.4)
    }

    func testTenInputsKeepAnUnfinishedQuestionnaireEditableAndRoundTripExactly() throws {
        let today = day(10)
        let profile = BodyProfile(confirmed: true)
        var draft = FitnessDraft(today: today)
        let inputs: [LifestyleMetric: String] = [
            .waist: "90", .pulse: "70", .sleep: "8", .regularity: "28", .steps: "9200",
            .lowZone: "120", .highZone: "20", .strength: "75", .oxygen: "48", .fat: "18"
        ]
        for (metric, text) in inputs { draft[metric] = text }
        let optional = try XCTUnwrap(draft.snapshot(profile: profile, day: today))
        XCTAssertTrue(optional.valid)
        XCTAssertNil(optional.heartCheck)
        draft.frequency = .several
        XCTAssertNil(draft.snapshot(profile: profile, day: today))
        draft.halfHour = true
        XCTAssertNil(draft.snapshot(profile: profile, day: today))
        draft.effort = .moderate
        let complete = try XCTUnwrap(draft.snapshot(profile: profile, day: today))
        XCTAssertTrue(complete.valid)
        XCTAssertEqual(complete.readings, optional.readings)
        XCTAssertEqual(complete.effects, optional.effects)
        XCTAssertEqual(complete.effects.map(\.tenths), [-6, -4, -3, -4, -1, -3, 6, 0, 1, -2])
        XCTAssertEqual(complete.label, "23.4 岁")
        XCTAssertEqual(complete.heartCheck?.activityIndex, 15)
        let reopened = FitnessDraft(today: today, last: complete)
        XCTAssertEqual(reopened.snapshot(profile: profile, day: today), complete)
    }

    func testPrefillUsesNewerHealthDataAndDoesNotOverwriteEditsOrClears() throws {
        let previous = check([.sleep: 7, .pulse: 67, .waist: 84, .fat: 16], date: 9)
        let today = day(10)
        var draft = FitnessDraft(today: today, last: previous)
        XCTAssertEqual(draft[.waist], "84.0")
        XCTAssertEqual(draft.sources[.pulse]?.date, day(9))
        XCTAssertEqual(draft[.oxygen], "")
        draft[.waist] = "83.5"
        draft[.fat] = ""
        draft.apply([
            .waist: LifestyleReading(value: 90, source: .health, date: today),
            .pulse: LifestyleReading(value: 65, source: .health, date: today, days: 6),
            .fat: LifestyleReading(value: 23, source: .health, date: today),
            .oxygen: LifestyleReading(value: 37, source: .health, date: day(11))
        ], on: today)
        let saved = try XCTUnwrap(draft.snapshot(profile: BodyProfile(confirmed: true), day: today))
        XCTAssertTrue(saved.valid)
        XCTAssertEqual(saved.readings[.waist]?.source, .manual)
        XCTAssertEqual(saved.readings[.waist]?.value, 83.5)
        XCTAssertEqual(saved.readings[.pulse]?.source, .health)
        XCTAssertEqual(saved.readings[.pulse]?.days, 6)
        XCTAssertEqual(saved.readings[.sleep]?.date, day(9))
        XCTAssertNil(saved.readings[.fat])
        XCTAssertNil(saved.readings[.oxygen])
        var same = FitnessDraft(today: today, last: saved)
        same.apply([.waist: LifestyleReading(value: 99, source: .health, date: today)], on: today)
        XCTAssertEqual(same[.waist], "83.5")
    }

    func testOnsetStandardDeviationSpansMidnightAndIgnoresOverlapsAndMissingDays() throws {
        let midnights = (3...5).map { calendar.startOfDay(for: start($0)) }
        var intervals = midnights.enumerated().map { index, midnight in
            DateInterval(start: midnight.addingTimeInterval(Double(index - 1) * 600), duration: 7.5 * 3600)
        }
        intervals.append(intervals[1])
        let nights = LifestyleSummary.nights(intervals: intervals, through: start(5), count: 7, calendar: calendar)
        let partial = LifestyleSummary.daily(
            sleep: nights.filter { $0.key != midnights[1] }, pulse: [:], steps: [:], on: day(5)
        )
        XCTAssertNil(partial[.regularity])
        XCTAssertNil(partial[.steps])
        let readings = LifestyleSummary.daily(
            sleep: nights, pulse: [start(1): 60, start(2): 80, start(3): .nan],
            steps: [start(1): 5500, start(4): 6401], on: day(5)
        )
        XCTAssertEqual(readings[.sleep]?.value, 7.5)
        XCTAssertEqual(readings[.sleep]?.days, 3)
        XCTAssertEqual(readings[.regularity]?.value, 8.2)
        XCTAssertEqual(readings[.steps]?.value, 5951)
        XCTAssertEqual(readings[.pulse]?.value, 70)
        XCTAssertEqual(readings[.pulse]?.days, 2)
    }

    func testWorkoutsDeduplicateDevicesRemovePausesAndDoNotBridgeHeartRateGaps() throws {
        let week = try XCTUnwrap(LifestyleSummary.week(before: start(10), calendar: calendar))
        func span(_ a: Double, _ b: Double) -> DateInterval {
            DateInterval(start: week.start.addingTimeInterval(a), end: week.start.addingTimeInterval(b))
        }
        let lifting = LifestyleSummary.Workout(window: span(0, 600), strength: true, pauses: [span(120, 180)])
        let beats = [0, 20, 40, 60, 80, 100, 120, 300].map { second in
            LifestyleSummary.Beat(date: week.start.addingTimeInterval(1200 + Double(second)), bpm: second < 60 ? 110 : 155)
        }
        let run = LifestyleSummary.Workout(window: span(1200, 1600), strength: false, readings: beats)
        let result = LifestyleSummary.training(
            workouts: [lifting, lifting, run, run], localStrength: [span(0, 600), span(540, 720)],
            age: 40, in: week, on: day(10)
        )
        XCTAssertEqual(result[.strength]?.value, 11)
        XCTAssertEqual(result[.strength]?.source, .combined)
        XCTAssertEqual(result[.highZone]?.value, 1)
        XCTAssertEqual(result[.lowZone]?.value, 1)
        let sparse = LifestyleSummary.training(
            workouts: [LifestyleSummary.Workout(window: span(1200, 1600), strength: false, readings: Array(beats.suffix(2)))],
            localStrength: [], age: 40, in: week, on: day(10)
        )
        XCTAssertTrue(sparse.isEmpty)
        let overlap = LifestyleSummary.training(
            workouts: [run], localStrength: [span(1200, 1260)], age: 40, in: week, on: day(10)
        )
        XCTAssertEqual(overlap[.strength]?.source, .vigor)
        XCTAssertEqual(overlap[.lowZone]?.value, 0)
        XCTAssertEqual(overlap[.highZone]?.value, 1)
    }

    func testRecordedFiveZoneDurationsTakePriorityAndSeparateMixedWeeks() throws {
        let week = try XCTUnwrap(LifestyleSummary.week(before: start(10), calendar: calendar))
        func span(_ a: Double, _ b: Double) -> DateInterval {
            DateInterval(start: week.start.addingTimeInterval(a), end: week.start.addingTimeInterval(b))
        }
        var run = LifestyleSummary.Workout(window: span(0, 660), strength: false, pauses: [span(60, 120)])
        let seconds = [60.0, 120, 180, 150, 90]
        let zones = try XCTUnwrap(LifestyleSummary.recordedZones(seconds, for: run, in: week, overlapping: false))
        XCTAssertEqual(zones.low, 360)
        XCTAssertEqual(zones.high, 240)
        XCTAssertNil(LifestyleSummary.recordedZones(seconds, for: run, in: week, overlapping: true))
        XCTAssertNil(LifestyleSummary.recordedZones(seconds, for: run, in: span(5, 660), overlapping: false))
        for invalid in [[0.0, 0, 0, 0, 0], [0, 1, 2], [0, -1, 3, 2, 0], [601, 0, 0, 0, 0], [.infinity, 0, 0, 1, 0]] {
            XCTAssertNil(LifestyleSummary.recordedZones(invalid, for: run, in: week, overlapping: false))
        }
        run.zoneTimes = zones
        run.readings = [.init(date: week.start, bpm: 170, end: span(0, 60).end)]
        let recorded = LifestyleSummary.training(workouts: [run], localStrength: [], age: 40, in: week, on: day(10))
        XCTAssertEqual(recorded[.lowZone]?.value, 6)
        XCTAssertEqual(recorded[.highZone]?.value, 4)
        XCTAssertEqual(recorded[.lowZone]?.source, .recordedZones)
        let cycle = LifestyleSummary.Workout(
            window: span(700, 820), strength: false,
            readings: [.init(date: span(700, 820).start, bpm: 110, end: span(700, 820).end)]
        )
        let mixed = LifestyleSummary.training(workouts: [cycle, run], localStrength: [], age: 40, in: week, on: day(10))
        XCTAssertEqual(mixed[.lowZone]?.value, 8)
        XCTAssertEqual(mixed[.highZone]?.value, 4)
        XCTAssertEqual(mixed[.highZone]?.source, .mixedZones)
    }

    func testCondensedHeartRateUsesRecordedIntervalsWithoutFillingTheGaps() throws {
        let week = try XCTUnwrap(LifestyleSummary.week(before: start(10), calendar: calendar))
        func time(_ offset: Double) -> Date { week.start.addingTimeInterval(offset) }
        let run = LifestyleSummary.Workout(
            window: DateInterval(start: time(10), end: time(310)), strength: false,
            pauses: [DateInterval(start: time(30), end: time(40))],
            readings: [
                .init(date: time(0), bpm: 170, end: time(100)),
                .init(date: time(90), bpm: 170, end: time(100)),
                .init(date: time(250), bpm: 110, end: time(320)),
                .init(date: time(120), bpm: 900, end: time(220))
            ]
        )
        let result = LifestyleSummary.training(
            workouts: [run, run], localStrength: [DateInterval(start: time(65), end: time(85))],
            age: 40, in: week, on: day(10)
        )
        XCTAssertEqual(result[.lowZone]?.value, 1)
        XCTAssertEqual(result[.highZone]?.value, 1)
        XCTAssertNil(result[.strength])
        XCTAssertEqual(result[.highZone]?.source, .estimatedZones)
    }

    func testWeeklyTrendCrossesYearWithoutFillingGapsOrCountingFutureRecords() throws {
        let input: [LifestyleMetric: Double] = [.steps: 7000, .sleep: 8, .pulse: 70]
        let entries = [check(input, date: 1), check(input, date: 5), check(input, date: 14), check(input, date: 20)]
        let weeks = LifestyleWeek.recent(entries, through: start(15), calendar: calendar)
        XCTAssertEqual(weeks.count, 8)
        XCTAssertEqual(weeks[5].records.count, 2)
        XCTAssertEqual(weeks[5].mean, entries[0].years)
        XCTAssertNil(weeks[6].mean)
        XCTAssertEqual(weeks[7].records.count, 1)
        XCTAssertEqual(calendar.component(.weekday, from: weeks[5].start), 2)
        XCTAssertEqual(calendar.component(.year, from: weeks[5].start), 2024)
    }

    @MainActor
    func testBuild16JournalUpgradeKeepsOriginalAndReplacesOnlyTodaysNewSnapshot() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "journal.json")
        let legacy = #"{"version":1,"checkIns":[{"day":{"stamp":20250110},"mood":3,"stress":2,"energy":4}],"assessments":[{"day":{"stamp":20250110},"age":29,"sex":"male","waist":83,"pulse":68,"pulseDays":3,"frequency":"once","effort":"moderate","halfHour":true}]}"#
        try Data(legacy.utf8).write(to: url)
        let store = WellbeingStore(folder: folder)
        await store.open()
        XCTAssertTrue(store.ready)
        let prior = try XCTUnwrap(store.journal.assessments.first)
        let draft = FitnessDraft(previous: prior, today: day(10))
        var edited = draft
        edited[.waist] = "81"
        edited[.sleep] = "7"
        var afterDeletion = FitnessDraft(today: day(10))
        afterDeletion.retainEdits(from: edited, original: draft)
        XCTAssertEqual(afterDeletion[.waist], "81")
        XCTAssertEqual(afterDeletion[.sleep], "7")
        XCTAssertTrue(afterDeletion[.pulse].isEmpty)
        XCTAssertNil(afterDeletion.habit)
        let new = try XCTUnwrap(draft.snapshot(profile: BodyProfile(confirmed: true), day: day(10)))
        try await store.update { $0.put(new) }
        let updated = check([.waist: 84, .sleep: 7.5, .pulse: 67])
        try await store.update { $0.put(updated); $0.put(updated) }
        let after = WellbeingStore(folder: folder)
        await after.open()
        XCTAssertTrue(after.ready)
        XCTAssertEqual(after.journal.version, 2)
        XCTAssertEqual(after.journal.lifestyleChecks, [updated])
        XCTAssertEqual(after.journal.assessments, [prior])
        XCTAssertEqual(after.journal.checkIns.first?.energy, 4)
        try await after.update { $0.removeLifestyle(on: updated.day) }
        XCTAssertEqual(after.journal.assessments, [prior])
        XCTAssertTrue(after.journal.lifestyleChecks.isEmpty)
    }
}
