import CoreGraphics

/// A rectangle expressed as fractions of a display's usable area, with a top-left origin.
public struct UnitRect: Codable, Hashable, Sendable {
    public var x, y, width, height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var maxX: Double { x + width }
    public var maxY: Double { y + height }

    /// Whether this lies within a display and is not empty. Stored settings may have been edited by hand.
    var isUsable: Bool { x >= 0 && y >= 0 && width > 0 && height > 0 && maxX <= 1.0001 && maxY <= 1.0001 }

    public static let full = UnitRect(x: 0, y: 0, width: 1, height: 1)
    public static let leftHalf = UnitRect(x: 0, y: 0, width: 0.5, height: 1)
    public static let rightHalf = UnitRect(x: 0.5, y: 0, width: 0.5, height: 1)
    public static let topHalf = UnitRect(x: 0, y: 0, width: 1, height: 0.5)
    public static let bottomHalf = UnitRect(x: 0, y: 0.5, width: 1, height: 0.5)
    public static let topLeft = UnitRect(x: 0, y: 0, width: 0.5, height: 0.5)
    public static let topRight = UnitRect(x: 0.5, y: 0, width: 0.5, height: 0.5)
    public static let bottomLeft = UnitRect(x: 0, y: 0.5, width: 0.5, height: 0.5)
    public static let bottomRight = UnitRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)

    /// Columns `start..<end` out of `count` equal columns, at full height.
    public static func columns(_ start: Int, _ end: Int, of count: Int) -> UnitRect {
        UnitRect(x: Double(start) / Double(count), y: 0, width: Double(end - start) / Double(count), height: 1)
    }

    /// Rows `start..<end` out of `count` equal rows, at full width.
    public static func rows(_ start: Int, _ end: Int, of count: Int) -> UnitRect {
        UnitRect(x: 0, y: Double(start) / Double(count), width: 1, height: Double(end - start) / Double(count))
    }
}
