import SwiftData
import SwiftUI

@main
struct TrainLogApp: App {
    @StateObject private var audioCueService = AudioCueService()
    @StateObject private var restTimer = RestTimerManager()
    @StateObject private var aiConfig = AIConfigurationStore()
    @StateObject private var watchSync = WatchSyncManager()
    @StateObject private var healthKit = HealthKitService()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(audioCueService)
                .environmentObject(restTimer)
                .environmentObject(aiConfig)
                .environmentObject(watchSync)
                .environmentObject(healthKit)
                .preferredColorScheme(.light)
        }
        .modelContainer(for: [
            WorkoutTemplate.self,
            TemplateExercise.self,
            TemplateSet.self,
            WorkoutSession.self,
            ExerciseEntry.self,
            SetEntry.self,
            MealEntry.self,
            FoodItem.self,
            WeeklyPlan.self,
            WeeklyPlanItem.self
        ])
    }
}
