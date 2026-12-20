import CoreGraphics

/// Computes where a window should go. Coordinates are global, with the origin at the
/// top-left corner of the primary display and y growing downwards.
public struct LayoutEngine: Sendable {
    /// Usable areas (without menu bar and Dock), ordered left to right.
    public let displays: [CGRect]
    public var margin: CGFloat
    /// When true, margins are only applied between windows, not along display edges.
    public var tightEdges: Bool
    /// When true, repeating Left or Right carries the window on to the adjacent display.
    public var repeatAcrossDisplays: Bool

    /// Distance within which an edge counts as touching the display edge. Generous, because the
    /// menu bar can take a strip that the reported usable area still includes.
    static let edgeTolerance: CGFloat = 40
    static let alignmentTolerance: CGFloat = 12

    public init(displays: [CGRect], margin: CGFloat = 0, tightEdges: Bool = false, repeatAcrossDisplays: Bool = true) {
        self.displays = displays.sorted { ($0.minX, $0.minY) < ($1.minX, $1.minY) }
        self.margin = margin
        self.tightEdges = tightEdges
        self.repeatAcrossDisplays = repeatAcrossDisplays
    }

    /// Index of the display showing most of `window`, or the nearest one if it is off screen.
    public func displayIndex(for window: CGRect) -> Int? {
        func overlap(_ area: CGRect) -> CGFloat {
            let common = area.intersection(window)
            return common.isNull ? 0 : common.width * common.height
        }
        func distance(_ area: CGRect) -> CGFloat { hypot(area.midX - window.midX, area.midY - window.midY) }
        guard let best = displays.indices.max(by: { overlap(displays[$0]) < overlap(displays[$1]) }) else { return nil }
        if overlap(displays[best]) > 0 { return best }
        return displays.indices.min { distance(displays[$0]) < distance(displays[$1]) }
    }

    /// The frame `action` should give `window`, or `nil` if the action does not apply.
    ///
    /// With `side`, repeating the action continues on the adjacent display in that direction.
    public func target(for action: WindowAction, side: WindowCommand.Side? = nil, window: CGRect,
                       original: CGRect? = nil) -> CGRect? {
        guard let current = displayIndex(for: window) else { return nil }
        let area = displays[current]
        switch action {
        case .tile(let unit):
            if repeatAcrossDisplays, let side, let next = continuation(of: unit, side: side, window: window, from: current) {
                return frame(for: unit.mirrored, in: displays[next])
            }
            return frame(for: unit, in: area)
        case .moveToDisplay(let offset):
            guard displays.count > 1 else { return nil }
            let count = displays.count
            let next = ((current + offset) % count + count) % count
            return frame(for: unit(of: window, in: area), in: displays[next])
        case .center:
            let size = CGSize(width: min(window.width, area.width), height: min(window.height, area.height))
            return CGRect(x: area.midX - size.width / 2, y: area.midY - size.height / 2,
                          width: size.width, height: size.height).rounded
        case .restore:
            return original
        }
    }

    /// The frame for `unit` in `area`, with margins applied.
    public func frame(for unit: UnitRect, in area: CGRect) -> CGRect {
        let outer = tightEdges ? 0 : margin
        func touches(_ value: Double, _ edge: Double) -> Bool { abs(value - edge) < 0.0001 }
        let left = area.minX + unit.x * area.width + (touches(unit.x, 0) ? outer : margin / 2)
        let right = area.minX + unit.maxX * area.width - (touches(unit.maxX, 1) ? outer : margin / 2)
        let top = area.minY + unit.y * area.height + (touches(unit.y, 0) ? outer : margin / 2)
        let bottom = area.minY + unit.maxY * area.height - (touches(unit.maxY, 1) ? outer : margin / 2)
        return CGRect(x: left, y: top, width: max(right - left, 1), height: max(bottom - top, 1)).rounded
    }

    /// Where a window that ended up larger than `target`, because the app has a minimum size, should
    /// go instead, or `nil` if it is fine where it is.
    ///
    /// The window keeps to the edge the target shares with the display, so a window too wide for the
    /// right half lines up with the right edge, and it is kept on the display.
    public func fitted(_ actual: CGRect, to target: CGRect) -> CGRect? {
        guard let index = displayIndex(for: target) else { return nil }
        let area = displays[index]
        let outer = (tightEdges ? 0 : margin) + 1
        func place(_ length: CGFloat, _ low: CGFloat, _ high: CGFloat, _ areaLow: CGFloat, _ areaHigh: CGFloat,
                   current: CGFloat) -> CGFloat {
            guard length > high - low + 1 else { return current }
            let atLow = low - areaLow <= outer, atHigh = areaHigh - high <= outer
            let start = atHigh && !atLow ? high - length : atLow ? low : (low + high - length) / 2
            return max(areaLow, min(start, areaHigh - length))
        }
        let x = place(actual.width, target.minX, target.maxX, area.minX, area.maxX, current: actual.minX)
        let y = place(actual.height, target.minY, target.maxY, area.minY, area.maxY, current: actual.minY)
        guard abs(x - actual.minX) > 1 || abs(y - actual.minY) > 1 else { return nil }
        return CGRect(origin: CGPoint(x: x, y: y), size: actual.size).rounded
    }

    /// Where a window of `size` should go for `target`: at the target, or, if it is larger, moved as
    /// `fitted(_:to:)` does.
    public func placed(_ target: CGRect, size: CGSize) -> CGRect {
        let window = CGRect(origin: target.origin, size: size)
        return CGRect(origin: fitted(window, to: target)?.origin ?? target.origin, size: size)
    }

    /// The fraction of `area` a window covers. Inverse of `frame(for:in:)`; edges close to the
    /// display edge snap to it so that a tiled window keeps its layout on another display.
    func unit(of window: CGRect, in area: CGRect) -> UnitRect {
        let tolerance = Self.edgeTolerance + (tightEdges ? 0 : margin)
        func low(_ value: CGFloat, _ origin: CGFloat, _ length: CGFloat) -> Double {
            value - origin <= tolerance ? 0 : min((value - margin / 2 - origin) / length, 1)
        }
        func high(_ value: CGFloat, _ origin: CGFloat, _ length: CGFloat) -> Double {
            origin + length - value <= tolerance ? 1 : max((value + margin / 2 - origin) / length, 0)
        }
        let x0 = low(window.minX, area.minX, area.width), x1 = high(window.maxX, area.minX, area.width)
        let y0 = low(window.minY, area.minY, area.height), y1 = high(window.maxY, area.minY, area.height)
        return UnitRect(x: x0, y: y0, width: max(x1 - x0, 0), height: max(y1 - y0, 0))
    }

    /// The adjacent display to continue on, if `window` already has the layout `unit`.
    private func continuation(of unit: UnitRect, side: WindowCommand.Side, window: CGRect, from current: Int) -> Int? {
        let next = current + (side == .left ? -1 : 1)
        guard displays.indices.contains(next) else { return nil }
        let area = displays[current], wanted = frame(for: unit, in: area)
        let near = Self.alignmentTolerance
        // Some apps cannot shrink to half a display, so accept wider windows aligned to the same side.
        guard window.width <= max(area.width * 0.75, wanted.width + near),
              abs(window.height - wanted.height) <= Self.edgeTolerance,
              abs(window.minY - wanted.minY) <= Self.edgeTolerance else { return nil }
        let aligned = abs(window.minX - wanted.minX) <= near
            || (side == .right && abs(window.maxX - wanted.maxX) <= near)
        return aligned ? next : nil
    }
}

extension CGRect {
    var rounded: CGRect {
        CGRect(x: minX.rounded(), y: minY.rounded(), width: width.rounded(), height: height.rounded())
    }
}
