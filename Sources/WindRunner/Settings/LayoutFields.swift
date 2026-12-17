import SwiftUI
import WindRunnerCore

/// Size and position as one row of percentages. Type a value, or press ↑ and ↓ to step it.
struct LayoutFields: View {
    let unit: UnitRect
    let onChange: (UnitRect) -> Void

    var body: some View {
        HStack(spacing: 0) {
            field("Width", unit.width) { $0.setWidth($1) }
            separator
            field("Height", unit.height) { $0.setHeight($1) }
            separator
            field("From left", unit.x) { $0.setX($1) }
            separator
            field("From top", unit.y) { $0.setY($1) }
        }
        .fieldBackground()
    }

    private var separator: some View { Rectangle().fill(.primary.opacity(0.1)).frame(width: 1, height: 26) }

    private func field(_ title: String, _ value: Double, _ change: @escaping (inout UnitRect, Double) -> Void) -> some View {
        PercentField(title: title, value: value) { new in
            var unit = unit
            change(&unit, new)
            onChange(unit)
        }
    }
}

private struct PercentField: View {
    let title: String
    let value: Double
    let onChange: (Double) -> Void
    @FocusState private var isFocused: Bool

    private var percent: Int { Int((value * 100).rounded()) }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11)).foregroundStyle(.secondary)
            HStack(spacing: 1) {
                TextField(title, value: Binding(get: { percent }, set: { set($0) }), format: .number)
                    .textFieldStyle(.plain).labelsHidden().focused($isFocused)
                    .font(.system(size: 15, weight: .medium)).monospacedDigit()
                    .fixedSize()
                    .onKeyPress(.upArrow) { step(1) }
                    .onKeyPress(.downArrow) { step(-1) }
                Text("%").font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .onTapGesture { isFocused = true }
        .overlay { if isFocused { RoundedRectangle(cornerRadius: Theme.fieldRadius).strokeBorder(Color.accentColor, lineWidth: 2) } }
    }

    private func set(_ new: Int) {
        // Leaving the field unchanged must not turn two thirds into 67%.
        if new != percent { onChange(Double(new) / 100) }
    }

    private func step(_ amount: Int) -> KeyPress.Result {
        set(percent + amount)
        return .handled
    }
}
