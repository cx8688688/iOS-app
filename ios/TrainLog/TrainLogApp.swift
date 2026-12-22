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
    @State private var showLaunchSplash = true

    var body: some Scene {
        WindowGroup {
            ZStack {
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
                        AppTheme.background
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

                if showLaunchSplash && loadErrorCode == nil {
                    LaunchSplashOverlay(isReady: records != nil) {
                        showLaunchSplash = false
                    }
                    .transition(.opacity)
                    .zIndex(10)
                }
            }
            .preferredColorScheme(.light)
        }
    }
}

private struct LaunchSplashOverlay: View {
    let isReady: Bool
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var logoScale: CGFloat = 0.76
    @State private var logoOpacity: Double = 0
    @State private var haloScale: CGFloat = 0.65
    @State private var dismissing = false

    var body: some View {
        ZStack {
            AppTheme.background

            Circle()
                .fill(AppTheme.sunshineYellow.opacity(0.28))
                .frame(width: 220, height: 220)
                .blur(radius: 55)
                .scaleEffect(haloScale)

            VStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.98, green: 0.84, blue: 0.24), AppTheme.sunshineYellow],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 88, height: 88)
                        .overlay(
                            RoundedRectangle(cornerRadius: 28, style: .continuous)
                                .stroke(Color.white.opacity(0.85), lineWidth: 1.5)
                        )
                        .shadow(color: AppTheme.sunshineYellow.opacity(0.35), radius: 18, x: 0, y: 10)

                    Image(systemName: "dumbbell.fill")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .rotationEffect(.degrees(-24))
                }

                Text("Vigor")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .foregroundStyle(AppTheme.textPrimary)
            }
            .scaleEffect(dismissing ? 1.08 : logoScale)
            .opacity(dismissing ? 0 : logoOpacity)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .onAppear {
            if reduceMotion {
                logoScale = 1
                logoOpacity = 1
                haloScale = 1
                scheduleDismissIfReady()
            } else {
                withAnimation(.spring(response: 0.48, dampingFraction: 0.72)) {
                    logoScale = 1.0
                    logoOpacity = 1.0
                    haloScale = 1.15
                }
                scheduleDismissIfReady()
            }
        }
        .onChange(of: isReady) { _, ready in
            if ready {
                scheduleDismissIfReady()
            }
        }
    }

    private func scheduleDismissIfReady() {
        guard isReady, !dismissing else { return }
        let holdDelay: TimeInterval = reduceMotion ? 0.12 : 0.58
        DispatchQueue.main.asyncAfter(deadline: .now() + holdDelay) {
            withAnimation(.easeOut(duration: reduceMotion ? 0.12 : 0.28)) {
                dismissing = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.14 : 0.30)) {
                onFinish()
            }
        }
    }
}
