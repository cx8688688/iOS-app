import SwiftUI

enum Palette {
    static let sun = Color(red: 1, green: 0.81, blue: 0.16)
    static let ink = Color(red: 0.095, green: 0.102, blue: 0.12)
    static let mint = Color(red: 0.07, green: 0.68, blue: 0.47)
    static let sky = Color(red: 0.12, green: 0.55, blue: 0.99)
    static let coral = Color(red: 1, green: 0.46, blue: 0.32)
    static let input = Color(uiColor: .tertiarySystemFill)
}

struct Daylight: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let dark = scheme == .dark
        ZStack {
            Color(uiColor: .systemGroupedBackground)
            LinearGradient(
                colors: [
                    Palette.sun.opacity(dark ? 0.14 : 0.24),
                    Color.clear,
                    Palette.sky.opacity(dark ? 0.08 : 0.05)
                ],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [Color.white.opacity(dark ? 0.045 : 0.92), .clear],
                center: .topTrailing, startRadius: 0, endRadius: 520
            )
            RadialGradient(
                colors: [Palette.mint.opacity(dark ? 0.05 : 0.04), .clear],
                center: .bottomLeading, startRadius: 0, endRadius: 420
            )
        }
        .ignoresSafeArea()
    }
}

private struct Surface: ViewModifier {
    var padding: CGFloat
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        let tint = Color(uiColor: .secondarySystemGroupedBackground)
        let border = LinearGradient(
            colors: scheme == .light
                ? [.white.opacity(0.95), .white.opacity(0.35)]
                : [.white.opacity(0.18), .white.opacity(0.05)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if opaque { shape.fill(tint) }
                else {
                    shape.fill(.thinMaterial)
                        .overlay(shape.fill(tint.opacity(scheme == .light ? 0.80 : 0.56)))
                }
            }
            .overlay(shape.strokeBorder(border, lineWidth: 1))
            .shadow(color: .black.opacity(scheme == .light ? 0.055 : 0.22), radius: 14, y: 7)
    }
}

private struct LiquidChrome: ViewModifier {
    let tint: Color?
    let interactive: Bool
    @Environment(\.accessibilityReduceTransparency) private var opaque

    @ViewBuilder func body(content: Content) -> some View {
        if opaque {
            content.background(tint ?? Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
        } else {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                if let tint {
                    content.glassEffect(.regular.tint(tint).interactive(interactive), in: Capsule())
                } else {
                    content.glassEffect(.regular.interactive(interactive), in: Capsule())
                }
            } else { fallback(content) }
            #else
            fallback(content)
            #endif
        }
    }

    private func fallback(_ content: Content) -> some View {
        content
            .background {
                Capsule().fill(.regularMaterial)
                    .overlay(Capsule().fill(tint?.opacity(0.94) ?? Color.clear))
            }
            .overlay(Capsule().strokeBorder(.white.opacity(0.52), lineWidth: 1))
            .shadow(color: .black.opacity(0.09), radius: 10, y: 4)
    }
}

extension View {
    func card(_ padding: CGFloat = 18) -> some View { modifier(Surface(padding: padding)) }

    func liquid(_ tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(LiquidChrome(tint: tint, interactive: interactive))
    }

    func savingError(_ message: Binding<String?>) -> some View {
        alert("未能完成操作", isPresented: Binding(
            get: { message.wrappedValue != nil },
            set: { if !$0 { message.wrappedValue = nil } }
        )) {
            Button("好") {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }

    func pageSpacing() -> some View {
        padding(.horizontal, 18).padding(.top, 7).padding(.bottom, 24)
            .frame(maxWidth: 660).frame(maxWidth: .infinity)
    }
}

struct SunnyButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let shape = Capsule()
        let fill = LinearGradient(
            colors: enabled
                ? [Color(red: 1, green: 0.87, blue: 0.28), Palette.sun]
                : [Color.gray.opacity(0.28), Color.gray.opacity(0.24)],
            startPoint: .top, endPoint: .bottom
        )
        configuration.label.font(.headline)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(enabled ? Palette.ink : Color.secondary)
            .background(fill, in: shape)
            .overlay(shape.strokeBorder(.white.opacity(enabled ? 0.45 : 0), lineWidth: 1))
            .shadow(color: enabled ? Palette.sun.opacity(configuration.isPressed ? 0.12 : 0.28) : .clear,
                    radius: configuration.isPressed ? 4 : 10, y: configuration.isPressed ? 2 : 5)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.975 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: configuration.isPressed)
    }
}

struct PoisePressStyle: ButtonStyle {
    var scale: CGFloat = 0.975
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: configuration.isPressed)
    }
}

struct IconButton: View {
    let icon: String
    let title: String
    var size: CGFloat = 44
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 18, weight: .medium))
                .frame(width: size, height: size).contentShape(Circle())
                .liquid(interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

struct SectionHeading<Trailing: View>: View {
    let title: String
    @ViewBuilder let trailing: Trailing
    var body: some View {
        HStack(spacing: 6) {
            Text(title).font(.title3.bold())
            Spacer(minLength: 4)
            trailing.font(.subheadline.weight(.medium))
        }
        .padding(.horizontal, 3)
    }
}

struct Meter: View {
    let ratio: Double
    var color = Palette.ink
    var track: Color = Palette.ink.opacity(0.12)
    var height: CGFloat = 7
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { bounds in
            Capsule().fill(track)
                .overlay(alignment: .leading) {
                    Capsule().fill(color.gradient)
                        .frame(width: max(0, bounds.size.width) * CGFloat(min(1, max(0, ratio))))
                        .animation(reduceMotion ? nil : .smooth(duration: 0.45), value: ratio)
                }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

struct SheetHeader: ToolbarContent {
    @Environment(\.dismiss) private var dismiss
    var title = "关闭"
    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button(title) { dismiss() } }
    }
}
