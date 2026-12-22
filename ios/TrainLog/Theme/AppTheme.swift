import SwiftUI

enum AppTheme {
    static let background = AppBackgroundView()
    static let cardSurface = Color.white.opacity(0.72)
    static let elevatedSurface = Color.white.opacity(0.62)
    static let cardBorder = Color.white.opacity(0.85)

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
                    Color(red: 0.96, green: 0.975, blue: 0.99),
                    Color(red: 0.955, green: 0.97, blue: 0.965),
                    Color(red: 0.97, green: 0.965, blue: 0.98)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(Color(red: 0.98, green: 0.85, blue: 0.36).opacity(0.16))
                .frame(width: 280, height: 280)
                .blur(radius: 85)
                .offset(x: 130, y: -260)

            Circle()
                .fill(Color(red: 0.42, green: 0.78, blue: 0.98).opacity(0.14))
                .frame(width: 300, height: 300)
                .blur(radius: 90)
                .offset(x: -140, y: -80)

            Circle()
                .fill(Color(red: 0.36, green: 0.86, blue: 0.64).opacity(0.14))
                .frame(width: 280, height: 280)
                .blur(radius: 90)
                .offset(x: 100, y: 260)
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
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(Color.white.opacity(0.64))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.95),
                                        Color.white.opacity(0.35),
                                        Color.black.opacity(0.04)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.15
                            )
                    )
            )
            .shadow(color: Color.black.opacity(0.055), radius: 14, x: 0, y: 6)
            .shadow(color: Color.white.opacity(0.5), radius: 1, x: 0, y: -0.5)
    }
}

struct LiquidPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.968 : 1.0)
            .brightness(configuration.isPressed ? -0.015 : 0)
            .animation(.spring(response: 0.26, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

struct StaggeredEntranceModifier: ViewModifier {
    let index: Int
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 16)
            .scaleEffect(appeared || reduceMotion ? 1 : 0.98)
            .onAppear {
                guard !appeared else { return }
                if reduceMotion {
                    appeared = true
                } else {
                    withAnimation(.spring(response: 0.46, dampingFraction: 0.84).delay(Double(index) * 0.055)) {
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

    func staggeredEntrance(_ index: Int) -> some View {
        modifier(StaggeredEntranceModifier(index: index))
    }
}
