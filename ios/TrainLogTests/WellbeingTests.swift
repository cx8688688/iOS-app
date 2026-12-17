import XCTest
@testable import TrainLog

final class WellbeingTests: XCTestCase {
    private let day = LocalDay(Date(timeIntervalSince1970: 1_750_000_000))

    private func assessment(
        age: Int = 25, sex: BiologicalSex = .male, waist: Double = 82, pulse: Double = 60,
        frequency: ExerciseFrequency = .several, effort: ExerciseEffort? = .moderate,
        duration: Bool? = true
    ) -> FitnessCheck {
        FitnessCheck(
            day: day, age: age, sex: sex, waist: waist, pulse: pulse, pulseDays: 4,
            frequency: frequency, effort: effort, halfHour: duration
        )
    }

    func testFormulaAndReferenceInterpolationAreSexSpecificAndBounded() throws {
        let men = try XCTUnwrap(assessment().estimate)
        XCTAssertEqual(men.peak, 56.702, accuracy: 0.0001)
        XCTAssertEqual(men.label, "≤25 岁")
        let women = try XCTUnwrap(assessment(age: 40, sex: .female, waist: 76, pulse: 68).estimate)
        XCTAssertEqual(women.peak, 40.394, accuracy: 0.0001)
        XCTAssertEqual(women.years, 34)
        XCTAssertNil(women.boundary)
        XCTAssertEqual(FitnessAge(peak: 49.1, sex: .male)?.years, 35)
        XCTAssertEqual(FitnessAge(peak: 38.4, sex: .female)?.years, 45)
        XCTAssertEqual(FitnessAge(peak: 35.3, sex: .male)?.years, 75)
        XCTAssertEqual(FitnessAge(peak: 28.2, sex: .female)?.label, "≥75 岁")
        XCTAssertNil(FitnessAge(peak: .nan, sex: .male))
        XCTAssertNil(FitnessAge(peak: 0, sex: .female))
        for sex in BiologicalSex.allCases {
            let curve = (1...800).compactMap { FitnessAge(peak: Double($0) / 10, sex: sex)?.years }
            XCTAssertEqual(curve.count, 800)
            XCTAssertEqual(curve, curve.sorted(by: >))
            XCTAssertTrue(curve.allSatisfy { (25...75).contains($0) })
        }
    }

    func testEachSurveyAnswerChangesFitnessInTheExpectedDirection() throws {
        XCTAssertEqual(assessment(frequency: .mostDays, effort: .vigorous).activityIndex, 45)
        XCTAssertEqual(assessment(effort: .light).activityIndex, 0)
        XCTAssertEqual(assessment(frequency: .rarely, effort: nil, duration: nil).activityIndex, 0)
        XCTAssertEqual(assessment(frequency: .once, duration: false).activityIndex, 5)
        let base = try XCTUnwrap(assessment(age: 40).estimate)
        for entry in [assessment(age: 40, waist: 92), assessment(age: 40, pulse: 72),
                      assessment(age: 40, frequency: .once), assessment(age: 40, effort: .light),
                      assessment(age: 40, duration: false)] {
            let changed = try XCTUnwrap(entry.estimate)
            XCTAssertLessThan(changed.peak, base.peak)
            XCTAssertGreaterThan(changed.years, base.years)
        }
        let active = try XCTUnwrap(assessment(age: 40, frequency: .mostDays, effort: .vigorous).estimate)
        XCTAssertLessThan(active.years, base.years)
    }

    func testNoEstimatesFromExampleProfileIncompleteOrInvalidMeasurements() throws {
        var draft = FitnessDraft(today: day)
        draft[.waist] = " 82,5 "
        draft[.pulse] = "60"
        draft.frequency = .several
        var profile = BodyProfile()
        XCTAssertNil(draft.snapshot(profile: profile, day: day)?.heartCheck)
        profile.confirmed = true
        XCTAssertNil(draft.snapshot(profile: profile, day: day)?.heartCheck)
        draft.halfHour = true
        draft.effort = .moderate
        XCTAssertNil(draft.snapshot(profile: BodyProfile(), day: day)?.heartCheck)
        let check = try XCTUnwrap(draft.snapshot(profile: profile, day: day)?.heartCheck)
        XCTAssertEqual(check.waist, 82.5)
        XCTAssertEqual(check.activityIndex, 15)
        draft.frequency = .rarely
        let inactive = try XCTUnwrap(draft.snapshot(profile: profile, day: day)?.heartCheck)
        XCTAssertNil(inactive.halfHour)
        XCTAssertNil(inactive.effort)
        XCTAssertEqual(inactive.activityIndex, 0)
        for input in ["NaN", "Inf", "7e1", "-55", "50.5.2", "", "0", "151"] {
            draft[.pulse] = input
            XCTAssertNil(draft.snapshot(profile: profile, day: day)?.heartCheck)
        }
        XCTAssertNil(assessment(age: 19).estimate)
        XCTAssertNil(assessment(age: 80).estimate)
        XCTAssertNil(assessment(waist: .infinity).estimate)
        XCTAssertNil(assessment(age: 79, waist: 200, pulse: 150, effort: .light).estimate)
        XCTAssertNil(assessment(pulse: 0).estimate)
        XCTAssertNil(assessment(duration: nil).estimate)
        let another = LocalDay(Date(timeIntervalSince1970: 1_750_100_000))
        XCTAssertEqual(FitnessDraft(previous: assessment(), today: another)[.pulse], "60.0")
        XCTAssertEqual(FitnessDraft(previous: assessment(), today: day).sources[.pulse]?.days, 4)
    }

    func testSleepWindowsUseWakeDateAndAccountForDaylightSaving() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 9, hour: 8)))
        let windows = HealthSummary.sleepWindows(through: now, count: 28, calendar: calendar)
        XCTAssertEqual(windows.count, 28)
        XCTAssertEqual(Set(windows.map { $0.day }).count, 28)
        XCTAssertEqual(windows.last?.window.end, now)
        let spring = windows[26]
        XCTAssertEqual(calendar.component(.day, from: spring.day), 8)
        XCTAssertEqual(spring.window.duration, 17 * 3600)
        let night = DateInterval(start: spring.window.start.addingTimeInterval(5 * 3600), duration: 6 * 3600)
        XCTAssertEqual(HealthSummary.sleepHours([night, night], in: spring.window), 6)
        XCTAssertNil(HealthSummary.sleepHours([night], in: windows[27].window))
        XCTAssertTrue(HealthSummary.sleepWindows(through: now, count: 0).isEmpty)
    }

    func testTrendUsesOnlyPairedDaysAndTreatsMultipleSessionsAsOneTrainingDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Shanghai"))
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10)))
        let dates = try (0...8).map { try XCTUnwrap(calendar.date(byAdding: .day, value: $0, to: start)) }
        let records = [0, 1, 2, 3, 4, 7, 8].map {
            CheckIn(day: LocalDay(dates[$0], calendar: calendar), mood: min(5, $0 + 1), stress: 4, energy: 2)
        }
        let trend = FeelingTrend(
            ending: dates[7], count: 7, records: records,
            sleep: [dates[1]: 6, dates[2]: 7, dates[3]: 8, dates[4]: 9, dates[5]: 12, dates[7]: .nan],
            workouts: [dates[1].addingTimeInterval(60), dates[2].addingTimeInterval(-1), dates[2], dates[5]],
            calendar: calendar
        )
        XCTAssertEqual(trend.days.count, 7)
        XCTAssertEqual(trend.days.first?.date, dates[1])
        XCTAssertEqual(trend.summary(.mood).count, 5)
        XCTAssertEqual(trend.summary(.stress).mean, 4)
        XCTAssertEqual(trend.summary(.energy).mean, 2)
        XCTAssertEqual(trend.summary(.mood) { $0.trained }.count, 2)
        XCTAssertEqual(trend.summary(.mood) { $0.trained }.mean, 2.5)
        XCTAssertEqual(trend.summary(.mood) { !$0.trained }.count, 3)
        XCTAssertEqual(trend.matchedSleep.mean, 7.5)
        XCTAssertEqual(trend.matchedSleep.count, 4)
        XCTAssertNil(trend.days.last?.hours)
        XCTAssertNil(trend.days[4].checkIn)
        XCTAssertEqual(records[1].day.shortLabel, "12月11日")
    }

    @MainActor
    func testLocalStoragePersistsEditsAndDeletesWithoutDuplicatesAndExcludesBackup() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = WellbeingStore(folder: folder)
        await store.open()
        XCTAssertTrue(store.ready)
        let first = CheckIn(day: day, mood: 1, stress: 3, energy: 4)
        let revised = CheckIn(day: day, mood: 5, stress: 2, energy: 3)
        let fitness = assessment()
        try await store.update { $0.put(first); $0.put(fitness) }
        try await store.update { $0.put(revised); $0.put(fitness) }
        let reloaded = WellbeingStore(folder: folder)
        await reloaded.open()
        XCTAssertEqual(reloaded.journal.checkIns, [revised])
        XCTAssertEqual(reloaded.journal.assessments, [fitness])
        XCTAssertEqual(try folder.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
        do {
            try await reloaded.update { $0.put(CheckIn(day: day, mood: 0, stress: 2, energy: 6)) }
            XCTFail("无效自评不能写入")
        } catch WellbeingJournal.Failure.invalid {}
        XCTAssertEqual(reloaded.journal.checkIns, [revised])
        try await reloaded.update { $0.removeCheckIn(on: day) }
        XCTAssertEqual(reloaded.journal.assessments, [fitness])
        try await reloaded.update { $0.removeAssessment(on: day) }
        let after = WellbeingStore(folder: folder)
        await after.open()
        XCTAssertTrue(after.ready)
        XCTAssertEqual(after.journal, WellbeingJournal())
    }

    @MainActor
    func testWriteFailureKeepsPriorStateAndRetryDoesNotDuplicateRecords() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "journal.json")
        let store = WellbeingStore(folder: folder)
        await store.open()
        let first = CheckIn(day: day, mood: 2, stress: 4, energy: 1)
        let revised = CheckIn(day: day, mood: 4, stress: 3, energy: 2)
        try await store.update { $0.put(first) }
        let savedFile = folder.appending(path: "saved.json")
        try FileManager.default.moveItem(at: file, to: savedFile)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        try Data([0]).write(to: file.appending(path: "conflict"))
        do {
            try await store.update { $0.put(revised) }
            XCTFail("写入冲突时必须提示失败")
        } catch {
            XCTAssertFalse(store.busy)
            XCTAssertEqual(store.journal.checkIns, [first])
        }
        try FileManager.default.removeItem(at: file)
        try FileManager.default.moveItem(at: savedFile, to: file)
        try await store.update { $0.put(revised) }
        let after = WellbeingStore(folder: folder)
        await after.open()
        XCTAssertEqual(after.journal.checkIns, [revised])
    }

    @MainActor
    func testUnreadableOrNewerJournalIsNotOverwrittenAndCanBeRetried() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "journal.json")
        let store = WellbeingStore(folder: folder)
        for source in ["{", #"{"version":2,"checkIns":[],"assessments":[]}"#] {
            let original = Data(source.utf8)
            try original.write(to: file)
            await store.open()
            XCTAssertFalse(store.ready)
            XCTAssertTrue(store.loadFailed)
            do {
                try await store.update { $0.put(assessment()) }
                XCTFail("不能覆盖未能打开的本机记录")
            } catch WellbeingJournal.Failure.unavailable {}
            XCTAssertEqual(try Data(contentsOf: file), original)
        }
        try JSONEncoder().encode(WellbeingJournal()).write(to: file)
        await store.open()
        XCTAssertTrue(store.ready)
        XCTAssertFalse(store.loadFailed)
    }
}
