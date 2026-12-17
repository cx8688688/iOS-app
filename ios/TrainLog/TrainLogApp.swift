import SwiftData
import SwiftUI

@main
struct TrainLogApp: App {
    @StateObject private var audioCueService = AudioCueService()
    @StateObject private var restTimer = RestTimerManager()
    @StateObject private var aiConfig = AIConfigurationStore()
    @StateObject private var watchSync = WatchSyncManager()
    @StateObject private var healthKit = HealthKitService()
    @StateObject private var wellbeing = WellbeingStore()
    @State private var records: ModelContainer?
    @State private var loadErrorCode: Int?

    var body: some Scene {
        WindowGroup {
            Group {
                if let records {
                    RootTabView()
                        .modelContainer(records)
                        .environmentObject(audioCueService)
                        .environmentObject(restTimer)
                        .environmentObject(aiConfig)
                        .environmentObject(watchSync)
                        .environmentObject(healthKit)
                        .environmentObject(wellbeing)
                        .task { await wellbeing.open() }
                } else if let loadErrorCode {
                    ContentUnavailableView {
                        Label("无法打开本机记录", systemImage: "externaldrive.badge.exclamationmark")
                    } description: {
                        Text("请解锁设备并检查剩余空间，然后重试。请勿卸载应用，以免丢失本机记录。\n错误代码 \(loadErrorCode)")
                    } actions: {
                        Button("重试") { self.loadErrorCode = nil }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    ProgressView("正在打开本机记录…")
                        .task {
                            do {
                                let container = try await RecordStore.open()
                                try Task.checkCancellation()
                                records = container
                            } catch is CancellationError {
                                return
                            } catch {
                                loadErrorCode = (error as NSError).code
                            }
                        }
                }
            }
            .preferredColorScheme(.light)
        }
    }
}
