import SwiftUI

enum AppTheme {
    static let background = AppBackgroundView()
    static let cardSurface = Color.white
    static let elevatedSurface = Color(red: 0.94, green: 0.95, blue: 0.97)
    static let cardBorder = Color.black.opacity(0.05)

    static let sunshineYellow = Color(red: 0.96, green: 0.77, blue: 0.09)
    static let stickyNoteYellow = Color(red: 1.00, green: 0.95, blue: 0.68)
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
        Color(red: 0.955, green: 0.960, blue: 0.970)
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
                    .fill(Color.white)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(Color.black.opacity(0.04), lineWidth: 1)
                    )
            )
            .shadow(color: Color.black.opacity(0.045), radius: 12, x: 0, y: 5)
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = AppTheme.cardCornerRadius, padding: CGFloat = 16) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, padding: padding))
    }
}
