import SwiftUI

/// Shared type, color and spacing for the settings window.
///
/// Controls follow the user's system accent color. WindRunner's own colors appear only in the preview.
enum Theme {
    // The standard system font throughout: San Francisco, with PingFang for Chinese names.
    static let title = Font.system(size: 20, weight: .semibold)
    static let label = Font.system(size: 13, weight: .semibold)
    static let body = Font.system(size: 13)
    static let note = Font.system(size: 12)
    static let group = Font.system(size: 11, weight: .semibold)

    static let margin: CGFloat = 28
    static let sectionSpacing: CGFloat = 22
    static let rowSpacing: CGFloat = 12

    static let fieldRadius: CGFloat = 9

    static let displayEdge = Color(red: 0.25, green: 0.72, blue: 0.71)
}

extension View {
    /// Secondary text that wraps instead of being cut off.
    func noteStyle() -> some View {
        font(Theme.note).foregroundStyle(.secondary).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
    }

    /// The shared look of the shortcut field and the size fields.
    func fieldBackground(isActive: Bool = false) -> some View {
        background(.background.opacity(0.7), in: .rect(cornerRadius: Theme.fieldRadius))
            .overlay(RoundedRectangle(cornerRadius: Theme.fieldRadius)
                .strokeBorder(isActive ? Color.accentColor : .primary.opacity(0.12), lineWidth: isActive ? 2 : 1))
    }
}
