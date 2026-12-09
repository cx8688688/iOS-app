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
    @State private var text: String = ""

    var body: some View {
        TextField("--", text: $text)
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.center)
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(AppTheme.textPrimary)
            .padding(.vertical, 7)
            .padding(.horizontal, 6)
            .background(AppTheme.elevatedSurface)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .onAppear { syncFromModel() }
            .onChange(of: weight) { _, _ in syncFromModel() }
            .onChange(of: text) { _, newValue in
                let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty {
                    weight = nil
                } else if let parsed = Double(trimmed), parsed >= 0 {
                    weight = parsed
                }
            }
    }

    private func syncFromModel() {
        guard let value = weight else {
            if !text.isEmpty { text = "" }
            return
        }
        let formatted = value.truncatingRemainder(dividingBy: 1) == 0
            ? String(Int(value))
            : String(format: "%.1f", value)
        if Double(text) != value {
            text = formatted
        }
    }
}

struct OptionalRepsField: View {
    @Binding var reps: Int?
    @State private var text: String = ""

    var body: some View {
        TextField("--", text: $text)
            .keyboardType(.numberPad)
            .multilineTextAlignment(.center)
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(AppTheme.textPrimary)
            .padding(.vertical, 7)
            .padding(.horizontal, 6)
            .background(AppTheme.elevatedSurface)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .onAppear { syncFromModel() }
            .onChange(of: reps) { _, _ in syncFromModel() }
            .onChange(of: text) { _, newValue in
                let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty {
                    reps = nil
                } else if let parsed = Int(trimmed), parsed >= 0 {
                    reps = parsed
                }
            }
    }

    private func syncFromModel() {
        guard let value = reps else {
            if !text.isEmpty { text = "" }
            return
        }
        let formatted = String(value)
        if text != formatted {
            text = formatted
        }
    }
}

enum Formatters {
    static func volume(_ kg: Double) -> String {
        if kg.truncatingRemainder(dividingBy: 1) == 0 {
            return "\(Int(kg)) kg"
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
