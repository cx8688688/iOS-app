import SwiftData
import SwiftUI

struct RootTabView: View {
    @State private var selectedTab = 0
    @State private var activeSession: WorkoutSession?

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeWorkoutView(
                onOpenSession: { session in
                    activeSession = session
                },
                onSwitchToTemplates: {
                    selectedTab = 1
                }
            )
            .tabItem {
                Label("训练", systemImage: "flame.fill")
            }
            .tag(0)

            TemplatesView(onStartSession: { session in
                activeSession = session
            })
            .tabItem {
                Label("模板", systemImage: "list.bullet.rectangle.portrait.fill")
            }
            .tag(1)

            DietView()
                .tabItem {
                    Label("饮食", systemImage: "fork.knife")
                }
                .tag(2)

            HistoryView()
                .tabItem {
                    Label("历史", systemImage: "clock.arrow.circlepath")
                }
                .tag(3)
        }
        .tint(AppTheme.primaryAccent)
        .fullScreenCover(item: $activeSession) { session in
            ActiveWorkoutView(session: session) {
                activeSession = nil
            }
        }
    }
}
