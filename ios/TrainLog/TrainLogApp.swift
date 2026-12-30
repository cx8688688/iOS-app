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
    @State private var logoScale: CGFloat = 0.68
    @State private var logoOpacity: Double = 0
    @State private var haloScale: CGFloat = 0.55
    @State private var ringScale: CGFloat = 0.78
    @State private var ringOpacity: Double = 0
    @State private var titleOffset: CGFloat = 14
    @State private var titleOpacity: Double = 0
    @State private var dismissing = false

    var body: some View {
        ZStack {
            AppTheme.background

            Circle()
                .fill(AppTheme.sunshineYellow.opacity(0.32))
                .frame(width: 240, height: 240)
                .blur(radius: 56)
                .scaleEffect(haloScale)

            Circle()
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.85), AppTheme.sunshineYellow.opacity(0.35), Color.clear],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2
                )
                .frame(width: 144, height: 144)
                .scaleEffect(ringScale)
                .opacity(ringOpacity)

            VStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.99, green: 0.86, blue: 0.26), AppTheme.sunshineYellow],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 92, height: 92)
                        .overlay(
                            RoundedRectangle(cornerRadius: 30, style: .continuous)
                                .stroke(Color.white.opacity(0.92), lineWidth: 1.5)
                        )
                        .shadow(color: AppTheme.sunshineYellow.opacity(0.38), radius: 22, x: 0, y: 12)

                    Image(systemName: "dumbbell.fill")
                        .font(.system(size: 38, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .rotationEffect(.degrees(-24))
                }
                .scaleEffect(logoScale)
                .opacity(logoOpacity)

                VStack(spacing: 4) {
                    Text("Vigor")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.textPrimary)

                    Text("轻盈记录 · 科学训练")
                        .font(.caption.weight(.semibold))
                        .tracking(2.5)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .offset(y: titleOffset)
                .opacity(titleOpacity)
            }
            .scaleEffect(dismissing ? 1.09 : 1.0)
            .opacity(dismissing ? 0 : 1)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .onAppear {
            if reduceMotion {
                logoScale = 1
                logoOpacity = 1
                haloScale = 1
                ringScale = 1
                ringOpacity = 0.6
                titleOffset = 0
                titleOpacity = 1
                scheduleDismissIfReady()
            } else {
                withAnimation(.spring(response: 0.56, dampingFraction: 0.68)) {
                    logoScale = 1.0
                    logoOpacity = 1.0
                    haloScale = 1.18
                }
                withAnimation(.easeOut(duration: 0.72).delay(0.10)) {
                    ringScale = 1.32
                    ringOpacity = 0.75
                }
                withAnimation(.spring(response: 0.52, dampingFraction: 0.80).delay(0.16)) {
                    titleOffset = 0
                    titleOpacity = 1.0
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
        let holdDelay: TimeInterval = reduceMotion ? 0.14 : 1.05
        DispatchQueue.main.asyncAfter(deadline: .now() + holdDelay) {
            withAnimation(.easeInOut(duration: reduceMotion ? 0.12 : 0.34)) {
                dismissing = true
                haloScale = 1.35
                ringOpacity = 0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.14 : 0.36)) {
                onFinish()
            }
        }
    }
}
