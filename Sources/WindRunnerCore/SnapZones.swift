import CoreGraphics

/// Maps the pointer position during a window drag to a layout.
///
/// Landscape: corners give quarters, sides give halves, the top edge maximises, and the bottom edge
/// gives thirds, with two-thirds zones where neighbouring thirds meet.
/// Portrait: sides give stacked thirds and the bottom edge gives left and right halves.
public enum SnapZones {
    static let edge: CGFloat = 6
    static let corner = 0.05

    /// - Parameters:
    ///   - point: Pointer position, in the same top-left coordinates as `display`.
    ///   - display: The full display frame, including menu bar and Dock.
    public static func layout(at point: CGPoint, in display: CGRect) -> UnitRect? {
        guard display.insetBy(dx: -1, dy: -1).contains(point) else { return nil }
        let x = Double((point.x - display.minX) / display.width)
        let y = Double((point.y - display.minY) / display.height)
        let portrait = display.height > display.width
        let atLeft = point.x - display.minX <= edge, atRight = display.maxX - point.x <= edge
        let atTop = point.y - display.minY <= edge, atBottom = display.maxY - point.y <= edge

        if atLeft || atRight {
            if y < (portrait ? corner : 0.25) { return atLeft ? .topLeft : .topRight }
            if y > (portrait ? 1 - corner : 0.75) { return atLeft ? .bottomLeft : .bottomRight }
            guard portrait else { return atLeft ? .leftHalf : .rightHalf }
            let row = min(Int(y * 3), 2)
            return .rows(row, row + 1, of: 3)
        }
        if atTop {
            if x < corner { return .topLeft }
            if x > 1 - corner { return .topRight }
            return .full
        }
        if atBottom {
            if x < corner { return .bottomLeft }
            if x > 1 - corner { return .bottomRight }
            if portrait { return x < 0.5 ? .leftHalf : .rightHalf }
            switch x {
            case ..<0.29: return .columns(0, 1, of: 3)
            case ..<0.38: return .columns(0, 2, of: 3)
            case ..<0.62: return .columns(1, 2, of: 3)
            case ..<0.71: return .columns(1, 3, of: 3)
            default: return .columns(2, 3, of: 3)
            }
        }
        return nil
    }
}
