import SwiftUI

struct InputNavigationBar<Field: Hashable>: View {
    let fields: [Field]
    let selected: Field
    let title: String
    let move: (Field?) -> Void

    var body: some View {
        HStack(spacing: 6) {
            step(-1, label: "上一项", icon: "chevron.up")
            step(1, label: "下一项", icon: "chevron.down")
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 2)
            Button("收起键盘") { move(nil) }
                .font(.subheadline.bold())
                .frame(minHeight: 44)
                .layoutPriority(1)
                .accessibilityIdentifier("input.dismiss")
        }
        .padding(.horizontal, 12)
        .background(.regularMaterial)
    }

    private func step(_ offset: Int, label: String, icon: String) -> some View {
        let target = fields.firstIndex(of: selected).map { $0 + offset }
        let next: Field? = target.flatMap { fields.indices.contains($0) ? fields[$0] : nil }
        return Button {
            if let next { move(next) }
        } label: {
            Image(systemName: icon)
                .font(.body.bold())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
        .accessibilityIdentifier(offset > 0 ? "input.next" : "input.previous")
        .disabled(next == nil)
    }
}
