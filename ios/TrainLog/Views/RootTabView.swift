import SwiftData
import SwiftUI

struct RootTabView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var watchSync: WatchSyncManager
    @EnvironmentObject private var restTimer: RestTimerManager

    @Query(sort: \WorkoutTemplate.updatedAt, order: .reverse) private var templates: [WorkoutTemplate]
    @Query(
        filter: #Predicate<WorkoutSession> { $0.statusRaw == "inProgress" },
        sort: \WorkoutSession.startedAt,
        order: .reverse
    ) private var inProgressSessions: [WorkoutSession]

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
                },
                onSwitchToDiet: {
                    selectedTab = 2
                },
                onSwitchToHistory: {
                    selectedTab = 3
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
        .onAppear {
            watchSync.syncTemplates(templates)
            watchSync.onCommandReceived = { command in
                handleWatchCommand(command)
            }
        }
        .onChange(of: templates.count) { _, _ in
            watchSync.syncTemplates(templates)
        }
    }

    private func handleWatchCommand(_ command: WatchActionCommand) {
        switch command {
        case let .startTemplate(templateId):
            guard inProgressSessions.isEmpty,
                  let template = templates.first(where: { $0.id == templateId }) else {
                return
            }
            let session = WorkoutEngine.startSession(from: template)
            modelContext.insert(session)
            try? modelContext.save()
            activeSession = session
            watchSync.syncActiveSession(session, restEndDate: restTimer.endDateSnapshot)

        case .completeSet, .addSet, .finishSession:
            guard let target = activeSession ?? inProgressSessions.first else { return }
            if WatchSyncManager.applyCommand(command, to: target) {
                try? modelContext.save()
                if target.status == .completed {
                    restTimer.skip()
                    watchSync.syncActiveSession(nil, restEndDate: nil)
                    activeSession = nil
                } else {
                    watchSync.syncActiveSession(target, restEndDate: restTimer.endDateSnapshot)
                }
            }
        }
    }
}
