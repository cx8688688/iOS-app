import SwiftUI

struct SetTypeBadgeButton: View {
    let type: SetType
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(type.shortLabel)
                .font(.caption.weight(.bold))
                .foregroundStyle(type.accentColor)
                .frame(width: 28, height: 28)
                .background(type.accentColor.opacity(0.16))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(type.accentColor.opacity(0.45), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("组类型 \(type.displayName)，轻点切换")
    }
}

struct OptionalWeightField: View {
    @Binding var weight: Double?
    @State private var text = ""

    var body: some View {
        TextField("--", text: Binding(get: { text }, set: update))
            .keyboardType(.decimalPad)
            .accessibilityLabel("重量，公斤")
            .trainingNumberStyle()
            .onChange(of: weight, initial: true) { _, value in
                if Double(text) != value {
                    text = value.map(Formatters.weight) ?? ""
                }
            }
    }

    private func update(_ value: String) {
        let number = value.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        if number.isEmpty || number == "." {
            text = number
            weight = nil
        } else if let parsed = Double(number), AIDraftParser.isValidNumber(parsed),
                  number.allSatisfy({ $0.isNumber || $0 == "." }) {
            text = number
            weight = parsed
        }
    }
}

struct OptionalRepsField: View {
    @Binding var reps: Int?
    @State private var text = ""

    var body: some View {
        TextField("--", text: Binding(get: { text }, set: update))
            .keyboardType(.numberPad)
            .accessibilityLabel("次数")
            .trainingNumberStyle()
            .onChange(of: reps, initial: true) { _, value in
                if Int(text) != value { text = value.map(String.init) ?? "" }
            }
    }

    private func update(_ value: String) {
        let number = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if number.isEmpty {
            text = ""
            reps = nil
        } else if let parsed = Int(number), parsed >= 0, parsed <= Int32.max {
            text = number
            reps = parsed
        }
    }
}

private extension View {
    func trainingNumberStyle() -> some View {
        multilineTextAlignment(.center)
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(AppTheme.textPrimary)
            .frame(minHeight: 42)
            .padding(.horizontal, 4)
            .background(AppTheme.elevatedSurface)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

enum Formatters {
    static func weight(_ value: Double) -> String {
        if let whole = Int(exactly: value) { return String(whole) }
        return String(value)
    }

    static func volume(_ kg: Double) -> String {
        if let whole = Int(exactly: kg) {
            return "\(whole) kg"
        }
        return String(format: "%.1f kg", kg)
    }

    static func duration(from start: Date, to end: Date) -> String {
        let totalSeconds = max(0, Int(end.timeIntervalSince(start)))
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        if minutes >= 60 {
            let hours = minutes / 60
            let remMin = minutes % 60
            return String(format: "%d:%02d:%02d", hours, remMin, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }

    static func countdown(_ seconds: Int) -> String {
        let safe = max(0, seconds)
        return String(format: "%02d:%02d", safe / 60, safe % 60)
    }
}
