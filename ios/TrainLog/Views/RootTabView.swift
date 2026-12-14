import SwiftData
import SwiftUI
import UIKit

private struct RecordDayKey: EnvironmentKey {
    static var defaultValue: Date { Calendar.current.startOfDay(for: Date()) }
}

extension EnvironmentValues {
    var recordDay: Date {
        get { self[RecordDayKey.self] }
        set { self[RecordDayKey.self] = newValue }
    }
}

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
    @EnvironmentObject private var audioCue: AudioCueService
    @State private var watchError: String?

    @State private var selectedTab = 0
    @State private var today = Calendar.current.startOfDay(for: Date())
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
        .environment(\.recordDay, today)
        .tint(AppTheme.textPrimary)
        .fullScreenCover(item: $activeSession) { session in
            ActiveWorkoutView(session: session) {
                activeSession = nil
            }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { refreshToday() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            refreshToday()
        }
        .onAppear {
            if let current = inProgressSessions.first {
                watchSync.syncActiveSession(current, restEndDate: restTimer.endDateSnapshot)
            }
            watchSync.syncTemplates(templates)
            watchSync.onCommandReceived = { command in
                do {
                    try handleWatchCommand(command)
                } catch {
                    watchError = "手表记录未能保存，请保留手表上的训练记录并重试。\(error.localizedDescription)"
                }
            }
        }
        .onChange(of: templates.map(\.updatedAt)) { _, _ in
            watchSync.syncTemplates(templates)
        }
        .alert("手表同步提示", isPresented: Binding(
            get: { watchError != nil }, set: { if !$0 { watchError = nil } }
        )) { Button("好", role: .cancel) {} } message: { Text(watchError ?? "") }
    }

    private func refreshToday() {
        let now = Date()
        today = Calendar.current.startOfDay(for: now)
        if healthKit.hasRequestedAccess {
            Task { await healthKit.refreshAllMetrics(for: now) }
        }
    }

    private func handleWatchCommand(_ command: WatchActionCommand) throws {
        switch command {
        case let .startTemplate(templateId):
            guard inProgressSessions.isEmpty,
                  let template = templates.first(where: { $0.id == templateId }) else { return }
            let session = WorkoutEngine.startSession(from: template)
            try RecordStore.commit(in: modelContext) { modelContext.insert(session) }
            activeSession = session
            watchSync.syncActiveSession(session, restEndDate: nil)

        case .completeSet, .addSet, .finishSession:
            guard let target = activeSession ?? inProgressSessions.first else { return }
            let wasCurrent = isCurrent(target.id)
            try RecordStore.commit(in: modelContext) {
                WatchSyncManager.applyCommand(command, to: target)
            }
            if target.status == .completed {
                finishWatchSession(target.id, wasCurrent: wasCurrent)
            } else {
                watchSync.syncActiveSession(target, restEndDate: restTimer.endDateSnapshot)
            }

        case let .syncProgress(snapshot):
            guard !watchSync.hasEnded(snapshot.sessionId) else {
                watchSync.endSession(snapshot.sessionId)
                return
            }
            guard let session = try WatchSyncManager.receive(snapshot, completed: false, in: modelContext) else {
                watchError = "手机上另有一场训练。手表训练可独立继续，结束后将单独保存。"
                return
            }
            guard session.status == .inProgress else {
                watchSync.endSession(snapshot.sessionId)
                return
            }
            if let end = snapshot.restEndDate, end > Date(), let next = WorkoutEngine.nextIncompleteSet(in: session) {
                restTimer.start(seconds: Int(ceil(end.timeIntervalSinceNow)), nextSet: next, audioCue: audioCue)
            } else {
                restTimer.skip()
            }
            watchSync.syncActiveSession(session, restEndDate: restTimer.endDateSnapshot, acknowledging: snapshot.editID)

        case let .syncCompletedSession(snapshot):
            let wasCurrent = isCurrent(snapshot.sessionId)
            if !watchSync.hasEnded(snapshot.sessionId) {
                _ = try WatchSyncManager.receive(snapshot, completed: true, in: modelContext)
            }
            finishWatchSession(snapshot.sessionId, wasCurrent: wasCurrent)
        }
    }

    private func isCurrent(_ id: UUID) -> Bool {
        (activeSession ?? inProgressSessions.first)?.id == id
    }

    private func finishWatchSession(_ id: UUID, wasCurrent: Bool) {
        if wasCurrent {
            restTimer.skip()
            activeSession = nil
        }
        watchSync.endSession(id)
    }
}
