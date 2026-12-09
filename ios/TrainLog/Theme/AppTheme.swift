import SwiftUI

enum AppTheme {
    static let background = Color(red: 0.04, green: 0.05, blue: 0.07)
    static let cardSurface = Color(red: 0.10, green: 0.11, blue: 0.14)
    static let elevatedSurface = Color(red: 0.14, green: 0.16, blue: 0.20)
    static let cardBorder = Color.white.opacity(0.08)

    static let primaryAccent = Color(red: 0.19, green: 0.82, blue: 0.35)
    static let workingBlue = Color(red: 0.20, green: 0.60, blue: 1.00)
    static let warmupAmber = Color(red: 1.00, green: 0.62, blue: 0.16)
    static let dropsetPurple = Color(red: 0.69, green: 0.40, blue: 1.00)
    static let failureRed = Color(red: 1.00, green: 0.32, blue: 0.32)

    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.65)
    static let textTertiary = Color.white.opacity(0.40)

    static let cardCornerRadius: CGFloat = 18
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
                            .stroke(AppTheme.cardBorder, lineWidth: 1)
                    )
            )
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = AppTheme.cardCornerRadius, padding: CGFloat = 16) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, padding: padding))
    }
}
