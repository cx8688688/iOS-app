import SwiftData
import SwiftUI
import UIKit
import XCTest
@testable import TrainLog

final class CompactLayoutTests: XCTestCase {
    @MainActor
    func testBlankPlanMealAndLocalAssessmentLoadOnCompactScreen() async throws {
        let container = try ModelContainer(
            for: WeeklyPlan.self, WeeklyPlanItem.self, MealEntry.self, FoodItem.self,
            WorkoutSession.self, ExerciseEntry.self, SetEntry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let health = HealthKitService()
        let settings = AIConfigurationStore()
        let screens = [
            AnyView(AIWeeklyPlanSheet()),
            AnyView(MealCaptureSheet(targetDate: Date())),
            AnyView(MealCaptureSheet(targetDate: Date(), manual: true)),
            AnyView(AssessmentDetailSheet(profile: .constant(BodyProfile()))),
            AnyView(MindSheet()),
            AnyView(FitnessAgeSheet(profile: .constant(BodyProfile()))),
            AnyView(FitnessAgeSheet(profile: .constant(BodyProfile(confirmed: true))))
        ]
        for screen in screens {
            let content = screen.modelContainer(container)
                .environmentObject(health)
                .environmentObject(settings)
                .environmentObject(WellbeingStore())
            checkLayout(content, width: 320, height: 568, textSize: .large)
            checkLayout(content, width: 390, height: 844, textSize: .xxLarge)
        }
        XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<MealEntry>()), 0)
        XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<WeeklyPlan>()), 0)
    }

    @MainActor
    func testLongPlanAndMealDraftsFitTheScrollWidth() async throws {
        let long = String(repeating: "较长的食物和训练内容，供排版检查。", count: 8)
        let meal = MealDraft(
            mealType: .dinner, items: [MealDraftItem(name: long, portion: long, kcal: 580.5)],
            notes: long, uncertainties: [long], rawInput: long
        )
        let form = MealForm(source: meal, targetDate: Date())
        let editor = MealDraftEditor(form: .constant(form), saving: false, onSave: { _, _ in })
            .environmentObject(HealthKitService())
        let plan = WeeklyPlanDraft(
            name: long, goalSummary: long, days: Weekday.allCases.map {
                WeeklyPlanDayDraft(weekday: $0, isRestDay: true, label: long)
            }, uncertainties: [long], dietAdvice: long
        )
        let weekEditor = WeeklyPlanEditor(draft: .constant(plan))
        let day = Calendar.current.startOfDay(for: Date())
        let yesterday = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -1, to: day))
        let samples = HealthSummary.previousDays(
            before: day, activity: [yesterday: 210], restingHeart: [yesterday: 64]
        )
        let history = HealthHistoryCard(snapshot: HealthSnapshot(previousDays: samples))
        for view in [AnyView(editor), AnyView(weekEditor), AnyView(history)] {
            checkLayout(view, width: 288, height: 6_000, textSize: .large)
            checkLayout(view, width: 358, height: 10_000, textSize: .xxLarge)
        }
    }

    @MainActor
    func testWellbeingCardsAndLargeTextFitTheAvailableWidth() throws {
        let date = Calendar.current.startOfDay(for: Date())
        let day = LocalDay(date)
        let data = FeelingTrend(
            ending: date, count: 28,
            records: [CheckIn(day: day, mood: 3, stress: 5, energy: 4)],
            sleep: [date: 7.1], workouts: [date]
        )
        let item = FitnessCheck(
            day: day, age: 39, sex: .female, waist: 84, pulse: 72, pulseDays: 6,
            frequency: .several, effort: .moderate, halfHour: true
        )
        let lifestyle = LifestyleCheck(
            day: day, age: 39, sex: .female, heightCm: 170,
            readings: [.waist: .init(value: 82, source: .manual, date: day),
                       .pulse: .init(value: 65, source: .health, date: day, days: 6),
                       .sleep: .init(value: 7.8, source: .health, date: day),
                       .oxygen: .init(value: 40.5, source: .health, date: day)],
            habit: item.habit
        )
        let views = [
            AnyView(LifestyleResultCard(entry: lifestyle, previous: nil)),
            AnyView(LifestyleFactors(entry: lifestyle)),
            AnyView(LifestyleTrend(records: [lifestyle], end: date)),
            AnyView(WellbeingShortcuts(profile: .constant(BodyProfile())).environmentObject(WellbeingStore())),
            AnyView(MindTrendCard(trend: data, feeling: .constant(.stress), days: .constant(28))
                .environmentObject(HealthKitService())),
            AnyView(FitnessResultCard(entry: item, previous: item))
        ]
        for view in views {
            checkLayout(view, width: 288, height: 6_000, textSize: .large)
            checkLayout(view, width: 358, height: 10_000, textSize: .xxLarge)
        }
    }

    @MainActor
    private func checkLayout<V: View>(_ content: V, width: CGFloat, height: CGFloat, textSize: DynamicTypeSize) {
        let controller = UIHostingController(rootView: content
            .environment(\.locale, Locale(identifier: "zh_CN"))
            .environment(\.dynamicTypeSize, textSize))
        let size = CGSize(width: width, height: height)
        controller.view.frame = CGRect(origin: .zero, size: size)
        controller.view.layoutIfNeeded()
        let fitting = controller.sizeThatFits(in: size)
        XCTAssertGreaterThan(fitting.height, 0)
        XCTAssertGreaterThan(fitting.width, 0)
        XCTAssertTrue(fitting.height.isFinite)
        XCTAssertLessThanOrEqual(fitting.width, width + 1)
    }
}
