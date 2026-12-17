import XCTest
@testable import TrainLog

final class M2CoreTests: XCTestCase {
    func testDailyCalorieBudgetForCutMaintainAndBulkModes() {
        var profile = BodyProfile(
            sex: .male,
            age: 25,
            heightCm: 175,
            weightKg: 70,
            activityLevel: .sedentary,
            dietGoal: .maintain,
            customDeltaKcal: nil
        )

        let bmr = NutritionCalculator.calculateBMR(profile: profile)
        XCTAssertEqual(bmr, 1673.75, accuracy: 0.01)

        let maintainBudget = NutritionCalculator.calculateDailyBudget(
            profile: profile,
            todayWorkoutBurnKcal: 250,
            todayConsumedKcal: 1200
        )
        XCTAssertEqual(maintainBudget.baseTdeeKcal, 2009, accuracy: 1)
        XCTAssertEqual(maintainBudget.recommendedMaxKcal, 2259, accuracy: 1)
        XCTAssertEqual(maintainBudget.remainingKcal, 1059, accuracy: 1)
        XCTAssertFalse(maintainBudget.isOverBudget)

        profile.dietGoal = .cut
        let cutBudget = NutritionCalculator.calculateDailyBudget(
            profile: profile,
            todayWorkoutBurnKcal: 250,
            todayConsumedKcal: 2000
        )
        XCTAssertEqual(cutBudget.recommendedMaxKcal, 1909, accuracy: 1)
        XCTAssertTrue(cutBudget.isOverBudget)

        profile.dietGoal = .weightLoss
        let weightLossBudget = NutritionCalculator.calculateDailyBudget(
            profile: profile,
            todayWorkoutBurnKcal: 250,
            todayConsumedKcal: 2000
        )
        XCTAssertEqual(weightLossBudget.recommendedMaxKcal, 1759, accuracy: 1)
        XCTAssertTrue(weightLossBudget.isOverBudget)

        profile.dietGoal = .bulk
        let bulkBudget = NutritionCalculator.calculateDailyBudget(
            profile: profile,
            todayWorkoutBurnKcal: 250,
            todayConsumedKcal: 2000
        )
        XCTAssertEqual(bulkBudget.recommendedMaxKcal, 2559, accuracy: 1)
        XCTAssertFalse(bulkBudget.isOverBudget)
    }

    func testWorkoutBurnEstimateUsesCompletedSetsOrDuration() {
        let start = Date()
        let end = start.addingTimeInterval(3600)
        let session = WorkoutSession(title: "推日", startedAt: start, endedAt: end, status: .completed)
        let bench = ExerciseEntry(order: 0, name: "卧推")
        bench.session = session
        let set = SetEntry(order: 0, type: .working, weightKg: 60, reps: 8, isCompleted: true)
        set.exercise = bench
        bench.sets = [set]
        session.exercises = [bench]

        let burn = NutritionCalculator.estimateWorkoutBurnKcal(sessions: [session], bodyWeightKg: 70)
        XCTAssertEqual(burn, 315, accuracy: 1)
    }

    func testParseWorkoutDraftPreservesWarmupPerSetDiffAndNullWeight() throws {
        let fencedJSON = """
        ```json
        {
          "title": "胸部训练",
          "exercises": [
            {
              "name": "杠铃卧推",
              "notes": "最后一组吃力",
              "sets": [
                {"type": "warmup", "weight_kg": 20, "reps": 15},
                {"type": "working", "weight_kg": 60, "reps": 8},
                {"type": "working", "weight_kg": 60, "reps": 6}
              ]
            },
            {
              "name": "哑铃飞鸟",
              "notes": "",
              "sets": [
                {"type": "working", "weight_kg": null, "reps": 12}
              ]
            }
          ],
          "notes": "",
          "uncertainties": ["飞鸟重量未记录"]
        }
        ```
        """

        let draft = try AIDraftParser.parseWorkoutDraft(from: fencedJSON, rawInput: "今天卧推和飞鸟")
        XCTAssertEqual(draft.exercises.count, 2)
        XCTAssertEqual(draft.exercises[0].sets[0].type, .warmup)
        XCTAssertEqual(draft.exercises[0].sets[1].reps, 8)
        XCTAssertEqual(draft.exercises[0].sets[2].reps, 6)
        XCTAssertNil(draft.exercises[1].sets[0].weightKg)
        XCTAssertEqual(draft.uncertainties, ["飞鸟重量未记录"])
    }

    func testParseWorkoutDraftRejectsEmptyOrNegativeValues() {
        let negativeWeight = """
        {"title":"测试","exercises":[{"name":"深蹲","sets":[{"type":"working","weight_kg":-10,"reps":5}]}]}
        """
        XCTAssertThrowsError(try AIDraftParser.parseWorkoutDraft(from: negativeWeight, rawInput: "深蹲"))

        let emptyExercises = """
        {"title":"测试","exercises":[]}
        """
        XCTAssertThrowsError(try AIDraftParser.parseWorkoutDraft(from: emptyExercises, rawInput: "无"))
    }

    func testParseMealDraftCalculatesTotalKcalAndRejectsInvalidKcal() throws {
        let mealJSON = """
        {
          "meal_type": "lunch",
          "items": [
            {"name": "鸡胸肉沙拉", "portion": "1份", "kcal": 320, "protein_g": 35, "carbs_g": 18, "fat_g": 10},
            {"name": "美式咖啡", "portion": "1杯", "kcal": 15}
          ],
          "notes": "少酱",
          "uncertainties": ["沙拉酱份量按常规估算"]
        }
        """

        let draft = try AIDraftParser.parseMealDraft(from: mealJSON, rawInput: "午餐鸡胸肉沙拉配美式")
        XCTAssertEqual(draft.mealType, .lunch)
        XCTAssertEqual(draft.items.count, 2)
        XCTAssertEqual(draft.totalKcal, 335, accuracy: 0.01)

        let badMealJSON = """
        {"meal_type":"dinner","items":[{"name":"未知","kcal":-50}]}
        """
        XCTAssertThrowsError(try AIDraftParser.parseMealDraft(from: badMealJSON, rawInput: "晚餐"))
    }

    func testParseTemplateDraftAndBuildWorkoutTemplate() throws {
        let json = """
        {
          "name": "胸肩三头模板",
          "notes": "热身充分",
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
        }
        """

        let draft = try AIDraftParser.parseTemplateDraft(from: json, rawInput: "练胸模板")
        XCTAssertEqual(draft.name, "胸肩三头模板")
        XCTAssertEqual(draft.exercises[0].defaultRestSeconds, 120)
        XCTAssertEqual(draft.exercises[0].sets[0].type, .warmup)

        let template = AIDraftParser.makeWorkoutTemplate(from: draft)
        XCTAssertEqual(template.sortedExercises.count, 1)
        XCTAssertEqual(template.sortedExercises[0].sortedSets.count, 2)
    }

    func testLocalAIProviderReturnsUnavailableError() async {
        let local = LocalAIProvider { _, _, _ in throw AIError.localModelUnavailable }
        do {
            _ = try await local.parseWorkout(text: "卧推60公斤8次")
            XCTFail("Expected localModelUnavailable")
        } catch let error as AIError {
            XCTAssertEqual(error, .localModelUnavailable)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}
