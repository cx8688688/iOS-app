import SwiftUI

enum AppTheme {
    static let background = AppBackgroundView()
    static let cardSurface = Color.white.opacity(0.62)
    static let elevatedSurface = Color.white.opacity(0.72)
    static let cardBorder = Color.white.opacity(0.82)

    static let primaryAccent = Color(red: 0.08, green: 0.68, blue: 0.36)
    static let workingBlue = Color(red: 0.08, green: 0.45, blue: 0.95)
    static let warmupAmber = Color(red: 0.92, green: 0.48, blue: 0.05)
    static let dropsetPurple = Color(red: 0.56, green: 0.28, blue: 0.92)
    static let failureRed = Color(red: 0.90, green: 0.22, blue: 0.24)

    static let textPrimary = Color(red: 0.09, green: 0.11, blue: 0.16)
    static let textSecondary = Color(red: 0.28, green: 0.33, blue: 0.42)
    static let textTertiary = Color(red: 0.48, green: 0.53, blue: 0.62)

    static let cardCornerRadius: CGFloat = 20
}

struct AppBackgroundView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.93, green: 0.96, blue: 1.00),
                    Color(red: 0.95, green: 0.98, blue: 0.96),
                    Color(red: 0.96, green: 0.95, blue: 1.00)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(Color(red: 0.45, green: 0.78, blue: 1.00).opacity(0.24))
                .frame(width: 300, height: 300)
                .blur(radius: 70)
                .offset(x: -110, y: -240)

            Circle()
                .fill(Color(red: 0.32, green: 0.88, blue: 0.62).opacity(0.22))
                .frame(width: 280, height: 280)
                .blur(radius: 75)
                .offset(x: 130, y: -60)

            Circle()
                .fill(Color(red: 0.72, green: 0.62, blue: 1.00).opacity(0.18))
                .frame(width: 260, height: 260)
                .blur(radius: 75)
                .offset(x: -80, y: 260)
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
                            .fill(Color.white.opacity(0.38))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.92),
                                        Color.white.opacity(0.32)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.1
                            )
                    )
            )
            .shadow(color: Color.black.opacity(0.06), radius: 14, x: 0, y: 6)
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = AppTheme.cardCornerRadius, padding: CGFloat = 16) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, padding: padding))
    }
}
