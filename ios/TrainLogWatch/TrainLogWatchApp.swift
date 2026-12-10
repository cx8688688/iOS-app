import SwiftUI

@main
struct TrainLogWatchApp: App {
    @StateObject private var manager = WatchWorkoutManager()

    var body: some Scene {
        WindowGroup {
            WatchContentView()
                .environmentObject(manager)
        }
    }
}
