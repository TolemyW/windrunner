import CoreGraphics

/// The smallest sizes windows have been seen to accept, so that a window that cannot get as small
/// as a layout is placed in one move the next time, instead of being moved and then corrected.
public struct MinimumSizes: Sendable {
    private var sizes: [UInt32: CGSize] = [:]

    public init() {}

    /// `wanted`, grown to the size the window is known to need.
    public func size(for window: UInt32, wanted: CGSize) -> CGSize {
        guard let known = sizes[window] else { return wanted }
        return CGSize(width: max(wanted.width, known.width), height: max(wanted.height, known.height))
    }

    /// Learns from a move that asked for `wanted` and ended with `actual`.
    public mutating func record(window: UInt32, wanted: CGSize, actual: CGSize) {
        let known = sizes[window] ?? .zero
        // Larger than asked: that is the minimum. Smaller than the known minimum: it was wrong.
        func learn(_ wanted: CGFloat, _ actual: CGFloat, _ known: CGFloat) -> CGFloat {
            actual > wanted + 1 ? actual : actual < known - 1 ? 0 : known
        }
        let size = CGSize(width: learn(wanted.width, actual.width, known.width),
                          height: learn(wanted.height, actual.height, known.height))
        if sizes.count > 500 { sizes.removeAll() } // Window numbers are not reused for long.
        sizes[window] = size == .zero ? nil : size
    }
}
