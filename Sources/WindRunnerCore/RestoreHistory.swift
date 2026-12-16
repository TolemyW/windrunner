import CoreGraphics

/// Remembers the frame each window had before WindRunner first changed it.
public struct RestoreHistory: Sendable {
    private struct Entry { var original: CGRect; var applied: CGRect }

    private var entries: [UInt32: Entry] = [:]
    private var order: [UInt32] = []
    private let capacity: Int

    public init(capacity: Int = 200) { self.capacity = capacity }

    public func original(for window: UInt32) -> CGRect? { entries[window]?.original }

    /// Records a change from `before` to `after`. Consecutive commands keep the first original frame;
    /// if the user moved or resized the window in between, `before` becomes the new original.
    public mutating func record(window: UInt32, before: CGRect, after: CGRect) {
        if let entry = entries[window], entry.applied.isClose(to: before) {
            entries[window]?.applied = after
            return
        }
        if entries[window] == nil { order.append(window) }
        entries[window] = Entry(original: before, applied: after)
        while order.count > capacity { entries[order.removeFirst()] = nil }
    }

    public mutating func forget(window: UInt32) {
        entries[window] = nil
        order.removeAll { $0 == window }
    }
}

extension CGRect {
    func isClose(to other: CGRect, tolerance: CGFloat = 4) -> Bool {
        abs(minX - other.minX) <= tolerance && abs(minY - other.minY) <= tolerance
            && abs(width - other.width) <= tolerance && abs(height - other.height) <= tolerance
    }
}
