import SwiftUI

enum AppTheme {
    static let background = AppBackgroundView()
    static let cardSurface = Color.white.opacity(0.96)
    static let elevatedSurface = Color(red: 0.94, green: 0.955, blue: 0.97)
    static let cardBorder = Color.white.opacity(0.92)

    static let sunshineYellow = Color(red: 0.96, green: 0.77, blue: 0.09)
    static let stickyNoteYellow = Color(red: 1.00, green: 0.94, blue: 0.62)
    static let darkCardSurface = Color(red: 0.08, green: 0.09, blue: 0.11)
    static let neonLime = Color(red: 0.77, green: 0.96, blue: 0.16)

    static let primaryAccent = Color(red: 0.10, green: 0.70, blue: 0.36)
    static let workingBlue = Color(red: 0.14, green: 0.46, blue: 0.95)
    static let warmupAmber = Color(red: 0.94, green: 0.50, blue: 0.06)
    static let dropsetPurple = Color(red: 0.56, green: 0.30, blue: 0.92)
    static let failureRed = Color(red: 0.90, green: 0.24, blue: 0.24)

    static let textPrimary = Color(red: 0.08, green: 0.09, blue: 0.12)
    static let textSecondary = Color(red: 0.36, green: 0.40, blue: 0.47)
    static let textTertiary = Color(red: 0.55, green: 0.59, blue: 0.65)

    static let cardCornerRadius: CGFloat = 24
}

struct AppBackgroundView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.95, green: 0.975, blue: 0.985),
                    Color(red: 0.955, green: 0.975, blue: 0.965),
                    Color(red: 0.965, green: 0.965, blue: 0.985)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(Color(red: 0.99, green: 0.86, blue: 0.34).opacity(0.22))
                .frame(width: 300, height: 300)
                .blur(radius: 82)
                .offset(x: 135, y: -270)

            Circle()
                .fill(Color(red: 0.38, green: 0.78, blue: 0.99).opacity(0.20))
                .frame(width: 320, height: 320)
                .blur(radius: 88)
                .offset(x: -145, y: -70)

            Circle()
                .fill(Color(red: 0.32, green: 0.88, blue: 0.64).opacity(0.20))
                .frame(width: 300, height: 300)
                .blur(radius: 88)
                .offset(x: 110, y: 260)
        }
        .ignoresSafeArea()
    }
}

struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = AppTheme.cardCornerRadius
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(AppTheme.cardSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(
                                LinearGradient(
                                    colors: [
                                        Color.white,
                                        Color.white.opacity(0.55),
                                        Color.black.opacity(0.05)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.0
                            )
                    )
            )
            .shadow(color: Color.black.opacity(0.048), radius: 14, x: 0, y: 6)
            .shadow(color: Color.black.opacity(0.02), radius: 2, x: 0, y: 1)
    }
}

struct LiquidGlassCapsuleModifier: ViewModifier {
    var tint: Color?

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            if let tint {
                content
                    .glassEffect(.regular.tint(tint).interactive(), in: Capsule())
            } else {
                content
                    .glassEffect(.regular.interactive(), in: Capsule())
            }
        } else {
            content
                .background(
                    Capsule()
                        .fill(tint?.opacity(0.85) ?? Color.white.opacity(0.75))
                        .background(.ultraThinMaterial, in: Capsule())
                )
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(0.85), lineWidth: 1)
                )
        }
    }
}

struct LiquidGlassRoundedModifier: ViewModifier {
    var cornerRadius: CGFloat = 16
    var tint: Color?

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(iOS 26.0, *) {
            if let tint {
                content
                    .glassEffect(.regular.tint(tint).interactive(), in: shape)
            } else {
                content
                    .glassEffect(.regular.interactive(), in: shape)
            }
        } else {
            content
                .background(
                    shape
                        .fill(tint?.opacity(0.22) ?? AppTheme.elevatedSurface)
                        .background(.ultraThinMaterial, in: shape)
                )
                .overlay(
                    shape
                        .stroke(Color.white.opacity(0.85), lineWidth: 1)
                )
        }
    }
}

struct LiquidPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.962 : 1.0)
            .brightness(configuration.isPressed ? -0.018 : 0)
            .animation(.spring(response: 0.24, dampingFraction: 0.68), value: configuration.isPressed)
    }
}

struct StaggeredEntranceModifier: ViewModifier {
    let index: Int
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 22)
            .scaleEffect(appeared || reduceMotion ? 1 : 0.965)
            .onAppear {
                guard !appeared else { return }
                if reduceMotion {
                    appeared = true
                } else {
                    withAnimation(.spring(response: 0.52, dampingFraction: 0.80).delay(Double(index) * 0.065)) {
                        appeared = true
                    }
                }
            }
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = AppTheme.cardCornerRadius, padding: CGFloat = 16) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, padding: padding))
    }

    func liquidGlassCapsule(tint: Color? = nil) -> some View {
        modifier(LiquidGlassCapsuleModifier(tint: tint))
    }

    func liquidGlassRounded(cornerRadius: CGFloat = 16, tint: Color? = nil) -> some View {
        modifier(LiquidGlassRoundedModifier(cornerRadius: cornerRadius, tint: tint))
    }

    func staggeredEntrance(_ index: Int) -> some View {
        modifier(StaggeredEntranceModifier(index: index))
    }
}
