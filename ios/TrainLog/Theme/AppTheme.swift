import SwiftUI

enum AppTheme {
    static let background = AppBackgroundView()
    static let cardSurface = Color.white
    static let elevatedSurface = Color(red: 0.945, green: 0.949, blue: 0.958)
    static let insetSurface = Color(red: 0.925, green: 0.930, blue: 0.942)
    static let cardBorder = Color.black.opacity(0.04)

    static let sunshineYellow = Color(red: 0.985, green: 0.815, blue: 0.165)
    static let stickyNoteYellow = Color(red: 0.996, green: 0.910, blue: 0.376)
    static let darkCardSurface = Color(red: 0.055, green: 0.058, blue: 0.068)
    static let neonLime = Color(red: 0.79, green: 0.97, blue: 0.18)

    static let primaryAccent = Color(red: 0.11, green: 0.72, blue: 0.39)
    static let workingBlue = Color(red: 0.15, green: 0.47, blue: 0.96)
    static let warmupAmber = Color(red: 0.95, green: 0.51, blue: 0.09)
    static let dropsetPurple = Color(red: 0.53, green: 0.33, blue: 0.93)
    static let failureRed = Color(red: 0.86, green: 0.21, blue: 0.19)

    static let textPrimary = Color(red: 0.07, green: 0.075, blue: 0.095)
    static let textSecondary = Color(red: 0.43, green: 0.45, blue: 0.50)
    static let textTertiary = Color(red: 0.62, green: 0.64, blue: 0.69)

    static let cardCornerRadius: CGFloat = 26

    static func displayNumber(size: CGFloat) -> Font {
        Font.system(size: size, weight: .black, design: .default)
            .width(.condensed)
            .monospacedDigit()
    }

    static func editorialHeadline(size: CGFloat) -> Font {
        Font.system(size: size, weight: .black, design: .default)
            .width(.condensed)
    }
}

struct AppBackgroundView: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(red: 0.961, green: 0.964, blue: 0.971),
                Color(red: 0.945, green: 0.949, blue: 0.958)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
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
                                        Color.black.opacity(0.03),
                                        Color.black.opacity(0.055)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.75
                            )
                    )
            )
            .shadow(color: Color.black.opacity(0.044), radius: 16, x: 0, y: 6)
            .shadow(color: Color.black.opacity(0.018), radius: 3, x: 0, y: 1)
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
                        .fill(tint?.opacity(0.88) ?? Color.white.opacity(0.92))
                        .background(.ultraThinMaterial, in: Capsule())
                )
                .overlay(
                    Capsule()
                        .stroke(Color.black.opacity(0.05), lineWidth: 0.75)
                )
                .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)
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
                        .fill(tint?.opacity(0.22) ?? Color.white.opacity(0.94))
                        .background(.ultraThinMaterial, in: shape)
                )
                .overlay(
                    shape
                        .stroke(Color.black.opacity(0.05), lineWidth: 0.75)
                )
                .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 3)
        }
    }
}

struct LiquidPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.968 : 1.0)
            .brightness(configuration.isPressed ? -0.015 : 0)
            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

struct StaggeredEntranceModifier: ViewModifier {
    let index: Int
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 14)
            .scaleEffect(appeared || reduceMotion ? 1 : 0.98)
            .onAppear {
                guard !appeared else { return }
                if reduceMotion {
                    appeared = true
                } else {
                    withAnimation(.spring(response: 0.44, dampingFraction: 0.84).delay(Double(index) * 0.048)) {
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
