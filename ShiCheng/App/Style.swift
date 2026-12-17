import SwiftUI

extension Color {
    static let canvas = Color(uiColor: .systemGroupedBackground)
    static let paper = Color(uiColor: .secondarySystemGroupedBackground)
    static let sun = Color(red: 1, green: 0.837, blue: 0.218)
    static let ink = Color(red: 0.048, green: 0.048, blue: 0.059)
}

extension View {
    func paperCard(_ radius: CGFloat = 26) -> some View {
        background(Color.paper, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    func floatingPill() -> some View {
        modifier(PillMaterial())
    }
}

private struct PillMaterial: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var solid
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        Group {
            if solid {
                content.background(Color.paper, in: Capsule())
            } else {
                #if compiler(>=6.2)
                if #available(iOS 26.0, *) {
                    content.glassEffect(.regular, in: Capsule())
                } else {
                    frosted(content)
                }
                #else
                frosted(content)
                #endif
            }
        }
        .shadow(color: .black.opacity(scheme == .dark ? 0.15 : 0.06), radius: 12, y: 5)
    }

    private func frosted(_ content: Content) -> some View {
        content
            .background(.regularMaterial, in: Capsule())
            .background(Color.paper.opacity(0.55), in: Capsule())
            .overlay {
                Capsule().strokeBorder(.primary.opacity(0.085), lineWidth: 0.7)
            }
    }
}

struct SunButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(LinearGradient(colors: [.sun, Color(red: 1, green: 0.87, blue: 0.31)],
                                       startPoint: .bottom, endPoint: .top), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.3), lineWidth: 1))
            .opacity(enabled ? (configuration.isPressed ? 0.82 : 1) : 0.48)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
    }
}

struct RoundIcon: View {
    let symbol: String
    var size: CGFloat = 46

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 19, weight: .semibold))
            .frame(width: size, height: size)
            .contentShape(Circle())
            .floatingPill()
            .accessibilityHidden(true)
    }
}

struct Screen<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18, content: content)
                .padding(.horizontal, 19)
                .padding(.vertical, 14)
                .frame(maxWidth: 610)
                .frame(maxWidth: .infinity)
        }
        .background(Color.canvas)
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }
}

struct PageTitle<Trailing: View>: View {
    let title: String
    @ViewBuilder let trailing: () -> Trailing
    @Environment(\.dynamicTypeSize) private var type

    init(_ title: String, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
        layout {
            Text(title)
                .font(.largeTitle.weight(.bold))
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
        .padding(.top, 3)
    }
}

struct Photo: View {
    let name: String
    var alignment: Alignment = .center

    init(_ name: String, alignment: Alignment = .center) {
        self.name = name
        self.alignment = alignment
    }

    var body: some View {
        Rectangle()
            .fill(.quaternary)
            .overlay(alignment: alignment) {
                let image = Image(name).resizable().scaledToFill()
                if name == "bjCorner" {
                    // The finial sits a quarter of the way down this 1122 × 1402 cover.
                    GeometryReader { box in
                        let excess = max(0, box.size.width * 1402 / 1122 - box.size.height)
                        image.frame(width: box.size.width, height: box.size.height)
                            .offset(y: excess * 0.25)
                    }
                } else {
                    image
                }
            }
            .clipped()
            .contentShape(Rectangle())
            .accessibilityHidden(true)
    }
}

struct Bookmark: View {
    let spot: Spot
    var route: Trail?
    @Environment(TravelStore.self) private var store

    var body: some View {
        let trail = route ?? store.trail
        let saved = store.passport[trail].saved.contains(spot.id)
        Button {
            store.toggleFavorite(spot, on: trail)
        } label: {
            Image(systemName: saved ? "bookmark.fill" : "bookmark")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.ink)
                .frame(width: 37, height: 37)
                .background(saved ? Color.sun : Color.white.opacity(0.88), in: Circle())
                .frame(width: 46, height: 46)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel((saved ? "取消收藏" : "收藏") + spot.name)
        .accessibilityIdentifier("save." + spot.id)
        .sensoryFeedback(.selection, trigger: saved)
    }
}

struct TabCapsule: View {
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var navigation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 0) {
            let city = store.trail.cityID
            ForEach(CityTab.allCases.filter { city == "beijing" || $0 != .guide }, id: \.self) { item in
                let selected = item == navigation.selection(in: city)
                let title = city == "beijing" && item == .discover ? "路线" : item.title
                Button {
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
                        navigation.show(item)
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.symbol + (selected ? ".fill" : ""))
                            .font(.system(size: 21, weight: .medium))
                        Text(title)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(.primary)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, minHeight: 53)
                    .background {
                        if selected {
                            Capsule()
                                .fill(.primary.opacity(0.075))
                                .matchedGeometryEffect(id: "tab", in: namespace)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title)
                .accessibilityIdentifier("tab." + item.rawValue)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(6)
        .floatingPill()
        .padding(.horizontal, 17)
        .padding(.vertical, 5)
        .frame(maxWidth: 540)
        .frame(maxWidth: .infinity)
    }
}

struct PhotoFan: View {
    let photos: [String]

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size.width
            let count = max(photos.count, 1)
            let mid = CGFloat(count - 1) / 2
            ForEach(photos.indices, id: \.self) { index in
                let offset = CGFloat(index) - mid
                Photo(photos[index])
                    .frame(width: size * 0.25, height: size * 0.31)
                    .clipShape(RoundedRectangle(cornerRadius: 21, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 21, style: .continuous)
                            .strokeBorder(.white, lineWidth: 3)
                    }
                    .shadow(color: .black.opacity(0.14), radius: 9, x: 0, y: 6)
                    .rotationEffect(.degrees(Double(offset) * 7))
                    .position(x: size * (0.5 + offset * 0.175), y: size * (0.175 + 0.033 * abs(offset)))
                    .zIndex(4 - abs(Double(offset)))
            }
        }
        .aspectRatio(2.52, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
