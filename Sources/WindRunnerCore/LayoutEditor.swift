import CoreGraphics

/// Turns a drag on a picture of a display into a layout, snapped to a 24 × 12 grid.
///
/// A drag that starts on an edge or corner of the window resizes it, one that starts inside moves it,
/// and one that starts on the empty display draws a new area.
public struct LayoutEditor: Equatable, Sendable {
    public enum Part: Equatable, Sendable {
        /// Horizontal and vertical edges being dragged: -1 for left or top, 1 for right or bottom, 0 for neither.
        case edges(horizontal: Int, vertical: Int)
        case inside, outside
    }

    public static let columns = 24, rows = 12

    private let original: UnitRect
    private let start: CGPoint
    private let size: CGSize
    private let part: Part

    /// - Parameters:
    ///   - unit: The layout when the drag starts.
    ///   - start: Where the drag starts, relative to the pictured display.
    ///   - size: Size of the pictured display.
    public init(unit: UnitRect, start: CGPoint, in size: CGSize) {
        original = unit
        self.start = start
        self.size = size
        part = Self.part(at: start, of: unit, in: size)
    }

    /// The part of the window at `point`.
    public static func part(at point: CGPoint, of unit: UnitRect, in size: CGSize, reach: CGFloat = 8) -> Part {
        let window = CGRect(x: unit.x * size.width, y: unit.y * size.height,
                            width: unit.width * size.width, height: unit.height * size.height)
        guard window.insetBy(dx: -reach, dy: -reach).contains(point) else { return .outside }
        func side(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> Int {
            let toLow = abs(value - low), toHigh = abs(value - high)
            return min(toLow, toHigh) > reach ? 0 : (toLow < toHigh ? -1 : 1)
        }
        let horizontal = side(point.x, window.minX, window.maxX), vertical = side(point.y, window.minY, window.maxY)
        return horizontal == 0 && vertical == 0 ? .inside : .edges(horizontal: horizontal, vertical: vertical)
    }

    public func unit(draggedTo point: CGPoint) -> UnitRect {
        let (x0, x1) = span(original.x, original.maxX, start.x / size.width, point.x / size.width, Self.columns) {
            if case .edges(let horizontal, _) = part { horizontal } else { 0 }
        }
        let (y0, y1) = span(original.y, original.maxY, start.y / size.height, point.y / size.height, Self.rows) {
            if case .edges(_, let vertical) = part { vertical } else { 0 }
        }
        return UnitRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }

    private func span(_ low: Double, _ high: Double, _ from: Double, _ to: Double, _ count: Int, edge: () -> Int) -> (Double, Double) {
        let cells = Double(count), step = 1 / cells
        func snap(_ value: Double) -> Double { min(max((value * cells).rounded() / cells, 0), 1) }
        switch part {
        case .edges:
            switch edge() {
            case -1: return (min(snap(to), high - step), high)
            case 1: return (low, max(snap(to), low + step))
            default: return (low, high)
            }
        case .inside:
            let length = high - low
            // Unmoved, the layout stays exactly as it was, even if it is not on the grid.
            guard abs(to - from) >= step / 2 else { return (low, high) }
            let moved = min(max(snap(low + to - from), 0), 1 - length)
            return (moved, moved + length)
        case .outside:
            func cell(_ value: Double) -> Double { min(max((value * cells).rounded(.down), 0), cells - 1) }
            return (min(cell(from), cell(to)) / cells, (max(cell(from), cell(to)) + 1) / cells)
        }
    }
}

extension UnitRect {
    /// The smallest width or height a layout can have.
    public static let minimumLength = 0.05

    /// Sets the width, moving the layout left if it would not fit.
    public mutating func setWidth(_ value: Double) {
        width = min(max(value, Self.minimumLength), 1)
        x = min(x, 1 - width)
    }

    /// Sets the height, moving the layout up if it would not fit.
    public mutating func setHeight(_ value: Double) {
        height = min(max(value, Self.minimumLength), 1)
        y = min(y, 1 - height)
    }

    public mutating func setX(_ value: Double) { x = min(max(value, 0), 1 - width) }
    public mutating func setY(_ value: Double) { y = min(max(value, 0), 1 - height) }

    /// The same layout on the opposite side.
    var mirrored: UnitRect { UnitRect(x: 1 - maxX, y: y, width: width, height: height) }
}
