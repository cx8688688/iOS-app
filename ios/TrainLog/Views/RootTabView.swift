import SwiftData
import SwiftUI

struct RootTabView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var watchSync: WatchSyncManager
    @EnvironmentObject private var restTimer: RestTimerManager
    @EnvironmentObject private var healthKit: HealthKitService
    @Environment(\.scenePhase) private var scenePhase

    @Query(sort: \WorkoutTemplate.updatedAt, order: .reverse) private var templates: [WorkoutTemplate]
    @Query(
        filter: #Predicate<WorkoutSession> { $0.statusRaw == "inProgress" },
        sort: \WorkoutSession.startedAt,
        order: .reverse
    ) private var inProgressSessions: [WorkoutSession]
    @Query private var allSessions: [WorkoutSession]

    @State private var selectedTab = 0
    @State private var activeSession: WorkoutSession?

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeWorkoutView(
                onOpenSession: { session in
                    activeSession = session
                },
                onSwitchToPlan: {
                    selectedTab = 1
                }
            )
            .tabItem {
                Label("主页", systemImage: "house.fill")
            }
            .tag(0)

            TemplatesView(onStartSession: { session in
                activeSession = session
            })
            .tabItem {
                Label("计划", systemImage: "list.clipboard.fill")
            }
            .tag(1)

            RecordsView()
                .tabItem {
                    Label("记录", systemImage: "chart.bar.fill")
                }
                .tag(2)

            ProfileView()
                .tabItem {
                    Label("自己", systemImage: "person.crop.circle.fill")
                }
                .tag(3)
        }
        .tint(AppTheme.textPrimary)
        .fullScreenCover(item: $activeSession) { session in
            ActiveWorkoutView(session: session) {
                activeSession = nil
            }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active && healthKit.hasRequestedAccess {
                Task { await healthKit.refreshAllMetrics(for: Date()) }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            Task { await healthKit.refreshAllMetrics(for: Date()) }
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

        case let .syncCompletedSession(snapshot):
            if let existing = allSessions.first(where: { $0.id == snapshot.sessionId }) {
                if existing.status != .completed {
                    existing.endedAt = snapshot.updatedAt
                    existing.status = .completed
                    try? modelContext.save()
                }
                return
            }
            let materialized = WatchSyncManager.materializeCompletedSession(from: snapshot)
            modelContext.insert(materialized)
            try? modelContext.save()
        }
    }
}
