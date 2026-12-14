import XCTest
@testable import TrainLog

final class M4CoreTests: XCTestCase {
    func testWeekdayMappingFromAppleCalendarWeekday() {
        XCTAssertEqual(Weekday.fromCalendarWeekday(2), .monday)
        XCTAssertEqual(Weekday.fromCalendarWeekday(6), .friday)
        XCTAssertEqual(Weekday.fromCalendarWeekday(7), .saturday)
        XCTAssertEqual(Weekday.fromCalendarWeekday(1), .sunday)
    }

    func testMuscleRecoveryDropsAfterRecentSessionAndRecommendsRecoveredGroup() {
        let now = Date()
        let recentLegSession = WorkoutSession(
            title: "臀腿核心（腿日）",
            startedAt: now.addingTimeInterval(-3 * 3600),
            endedAt: now.addingTimeInterval(-2 * 3600),
            status: .completed
        )
        let squat = ExerciseEntry(order: 0, name: "杠铃颈后深蹲")
        squat.session = recentLegSession
        let set = SetEntry(order: 0, type: .working, weightKg: 80, reps: 6, isCompleted: true)
        set.exercise = squat
        squat.sets = [set]
        recentLegSession.exercises = [squat]

        let statuses = MuscleRecoveryEngine.evaluateRecovery(sessions: [recentLegSession], now: now)
        let legStatus = statuses.first { $0.group == .legs }!
        let chestStatus = statuses.first { $0.group == .chest }!

        XCTAssertLessThan(legStatus.recoveryPercent, 35)
        XCTAssertEqual(chestStatus.recoveryPercent, 100)
        XCTAssertEqual(MuscleRecoveryEngine.recommendedGroupToday(from: statuses), .chest)
    }

    func testParseAndMaterializeWeeklyPlanCreatesLinkedTemplatesAndRestDays() throws {
        let json = """
        {
          "name": "每周3练推拉腿",
          "goal_summary": "兼顾力量与恢复",
          "days": [
            {
              "weekday": 1,
              "is_rest_day": false,
              "label": "推日",
              "exercises": [
                {
                  "name": "杠铃平板卧推",
                  "default_rest_seconds": 120,
                  "sets": [
                    {"type": "warmup", "weight_kg": 20, "reps": 15},
                    {"type": "working", "weight_kg": 60, "reps": 8}
                  ]
                }
              ]
            },
            {
              "weekday": 2,
              "is_rest_day": true,
              "label": "休息日",
              "exercises": []
            },
            {
              "weekday": 3,
              "is_rest_day": false,
              "label": "拉日",
              "exercises": [
                {
                  "name": "高位下拉",
                  "default_rest_seconds": 90,
                  "sets": [
                    {"type": "working", "weight_kg": 50, "reps": 10}
                  ]
                }
              ]
            }
          ]
        }
        """

        let draft = try AIDraftParser.parseWeeklyPlanDraft(from: json, rawInput: "每周3练")
        XCTAssertEqual(draft.days.count, 7)

        let materialized = AIDraftParser.materializeWeeklyPlan(from: draft)
        XCTAssertEqual(materialized.templates.count, 2)
        XCTAssertEqual(materialized.plan.sortedDays.count, 7)

        let mondayItem = materialized.plan.item(for: .monday)
        XCTAssertFalse(mondayItem?.isRestDay ?? true)
        XCTAssertNotNil(mondayItem?.templateId)
        XCTAssertTrue(materialized.templates.contains { $0.id == mondayItem?.templateId })

        let tuesdayItem = materialized.plan.item(for: .tuesday)
        XCTAssertTrue(tuesdayItem?.isRestDay ?? false)
        XCTAssertNil(tuesdayItem?.templateId)
    }

    func testScienceEvidenceLibraryCoversAllCategoriesWithCitations() {
        var identifiers = Set<Int>()
        for category in EvidenceCategory.allCases {
            let topics = ScienceEvidenceLibrary.topics(for: category)
            XCTAssertFalse(topics.isEmpty, "Missing evidence topic for \(category.rawValue)")
            for topic in topics {
                XCTAssertFalse(topic.references.isEmpty)
                XCTAssertFalse(topic.practicalRule.isEmpty)
                for reference in topic.references {
                    XCTAssertTrue(identifiers.insert(reference.pubMedID).inserted)
                    XCTAssertGreaterThan(reference.pubMedID, 0)
                    XCTAssertEqual(reference.url?.absoluteString, "https://pubmed.ncbi.nlm.nih.gov/\(reference.pubMedID)/")
                    XCTAssertFalse(reference.takeaway.isEmpty)
                }
            }
        }
    }
}
