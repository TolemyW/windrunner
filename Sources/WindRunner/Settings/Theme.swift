import SwiftUI

/// Shared type, color and spacing for the settings window.
///
/// Controls follow the user's system accent color. WindRunner's own colors appear only on the stage,
/// so that the window being arranged is always the brightest thing in view.
enum Theme {
    /// Titles use the expanded width of the system font: type that is stretched like a window.
    static let title = Font.system(size: 22, weight: .semibold).width(.expanded)
    static let label = Font.system(size: 13, weight: .semibold)
    static let body = Font.system(size: 13)
    static let note = Font.system(size: 12)
    static let group = Font.system(size: 11, weight: .semibold)

    static let margin: CGFloat = 28
    static let sectionSpacing: CGFloat = 22
    static let rowSpacing: CGFloat = 12

    static let display = Color(red: 0.07, green: 0.33, blue: 0.44)
    static let displayEdge = Color(red: 0.25, green: 0.72, blue: 0.71)
    static let paper = Color(red: 0.95, green: 0.98, blue: 0.98)
}

extension View {
    /// Secondary text that wraps instead of being cut off.
    func noteStyle() -> some View {
        font(Theme.note).foregroundStyle(.secondary).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
    }
}
