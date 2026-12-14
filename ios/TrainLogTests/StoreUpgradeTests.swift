import Foundation
import SwiftData
import XCTest
@testable import TrainLog

private enum OriginalWeek {
    @Model
    final class WeeklyPlan {
        var id: UUID
        var name: String
        var goalSummary: String
        var createdAt: Date
        var updatedAt: Date
        @Relationship(deleteRule: .cascade, inverse: \WeeklyPlanItem.plan)
        var days: [WeeklyPlanItem]

        init() {
            id = UUID()
            name = "旧版计划"
            goalSummary = "每周两天"
            let now = Date()
            createdAt = now
            updatedAt = now
            days = []
        }
    }

    @Model
    final class WeeklyPlanItem {
        var id: UUID
        var weekdayRaw: Int
        var label: String
        var templateId: UUID?
        var isRestDay: Bool
        var plan: WeeklyPlan?

        init(day: Int, templateId: UUID?) {
            self.id = UUID()
            self.weekdayRaw = day
            self.label = templateId == nil ? "休息日" : "力量训练"
            self.templateId = templateId
            self.isRestDay = templateId == nil
        }
    }
}

final class StoreUpgradeTests: XCTestCase {
    @MainActor
    private func writePreviousStore(at url: URL) throws -> UUID {
        let container = try ModelContainer(
            for: WorkoutTemplate.self, TemplateExercise.self, TemplateSet.self, WorkoutSession.self,
            ExerciseEntry.self, SetEntry.self, MealEntry.self, FoodItem.self,
            OriginalWeek.WeeklyPlan.self, OriginalWeek.WeeklyPlanItem.self,
            configurations: ModelConfiguration(url: url, cloudKitDatabase: .none)
        )
        let writer = container.mainContext
        let templates = WorkoutEngine.sampleTemplates()
        for template in templates { writer.insert(template) }
        let plan = OriginalWeek.WeeklyPlan()
        writer.insert(plan)
        for day in 1...7 {
            let target = day == 1 ? templates[0].id : (day == 4 ? templates[1].id : nil)
            plan.days.append(OriginalWeek.WeeklyPlanItem(day: day, templateId: target))
        }
        let workout = WorkoutEngine.startSession(from: templates[1])
        workout.status = .completed
        workout.endedAt = Date()
        workout.sortedExercises[0].sortedSets[1].isCompleted = true
        writer.insert(workout)
        let meal = MealEntry(
            rawInput: "之前的午餐",
            items: [FoodItem(order: 0, name: "米饭", kcal: 190)]
        )
        meal.recalculateTotals()
        writer.insert(meal)
        try writer.save()
        return plan.id
    }

    @MainActor
    func testUpgradePreservesSevenDaysLinkedTemplatesWorkoutsAndMeals() async throws {
        let files = FileManager.default
        let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: directory) }
        let url = directory.appendingPathComponent("upgrade.store")
        let originalID = try writePreviousStore(at: url)
        let container = try await RecordStore.open(configuration: ModelConfiguration(url: url, cloudKitDatabase: .none))
        let reader = container.mainContext
        let plan = try XCTUnwrap(reader.fetch(FetchDescriptor<WeeklyPlan>()).first)
        XCTAssertEqual(plan.id, originalID)
        XCTAssertEqual(plan.name, "旧版计划")
        XCTAssertNil(plan.sourceText)
        XCTAssertNil(plan.dietAdvice)
        XCTAssertEqual(plan.sortedDays.map(\.weekdayRaw), Array(1...7))
        let templateIDs = try reader.fetch(FetchDescriptor<WorkoutTemplate>()).map(\.id)
        XCTAssertEqual(templateIDs.count, 2)
        XCTAssertEqual(Set(plan.days.compactMap(\.templateId)), Set(templateIDs))
        let session = try XCTUnwrap(reader.fetch(FetchDescriptor<WorkoutSession>()).first)
        XCTAssertEqual(WorkoutEngine.calculateStats(for: session).completedWorkingSets, 1)
        let meal = try XCTUnwrap(reader.fetch(FetchDescriptor<MealEntry>()).first)
        XCTAssertEqual(meal.rawInput, "之前的午餐")
        XCTAssertEqual(meal.items.first?.kcal, 190)
        plan.sourceText = "补充的训练要求"
        try reader.save()
        let fresh = ModelContext(container)
        XCTAssertEqual(try fresh.fetch(FetchDescriptor<WeeklyPlan>()).first?.sourceText, "补充的训练要求")
    }

    @MainActor
    func testOpeningStorePreservesObstructionAndCanRetryInTheSameLocation() async throws {
        let files = FileManager.default
        let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: directory) }
        let parent = directory.appendingPathComponent("Application Support")
        let sentinel = Data("已有内容".utf8)
        try sentinel.write(to: parent)
        let target = parent.appendingPathComponent("default.store")
        let configuration = ModelConfiguration(url: target, cloudKitDatabase: .none)
        do {
            _ = try await RecordStore.open(configuration: configuration)
            XCTFail("Storage must report a blocked parent directory")
        } catch {
            XCTAssertEqual(try Data(contentsOf: parent), sentinel)
        }
        try files.removeItem(at: parent)
        let container = try await RecordStore.open(configuration: configuration)
        let meal = MealEntry(rawInput: "测试餐")
        container.mainContext.insert(meal)
        try container.mainContext.save()
        XCTAssertTrue(files.fileExists(atPath: target.path))
        let reader = ModelContext(container)
        XCTAssertEqual(try reader.fetch(FetchDescriptor<MealEntry>()).map(\.rawInput), ["测试餐"])
    }
}
