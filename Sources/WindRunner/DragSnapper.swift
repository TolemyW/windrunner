import AppKit
import WindRunnerCore

/// Tiles a window when it is dragged to a display edge. Watches mouse presses and drags only, never the keyboard,
/// and works in both modes because window positions can be read without a permission.
@MainActor
final class DragSnapper {
    var onSnap: ((UnitRect, TargetWindow) -> Void)?
    var isIgnored: ((String?) -> Bool)?
    var previewFrame: ((UnitRect, CGRect) -> CGRect?)?

    private var monitor: Any?
    private var start: TargetWindow?
    /// Where the mouse button went down, so that the window there is the one tracked.
    private var pressedAt: CGPoint?
    private var isMovingWindow = false
    private var zone: UnitRect?
    private var lastCheck: TimeInterval = 0
    private let preview = SnapPreview()

    var isEnabled: Bool {
        get { monitor != nil }
        set {
            guard newValue != isEnabled else { return }
            if newValue {
                monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) { [weak self] event in
                    let type = event.type, time = event.timestamp
                    MainActor.assumeIsolated {
                        switch type {
                        case .leftMouseDown: self?.reset(); self?.pressedAt = Displays.flip(NSEvent.mouseLocation)
                        case .leftMouseUp: self?.finish()
                        default: self?.dragged(at: time)
                        }
                    }
                }
            } else {
                monitor.map(NSEvent.removeMonitor)
                monitor = nil
                reset()
            }
        }
    }

    private func dragged(at time: TimeInterval) {
        guard time - lastCheck >= 0.04 else { return }
        lastCheck = time
        guard let start else {
            // The window under the press, not the frontmost one: an app's small windows can sit above
            // the one being dragged and move along with it.
            start = pressedAt.flatMap(WindowInspector.window(at:))
            return
        }
        if !isMovingWindow {
            // A moving window changes position but not size; resizing or selecting text does not count.
            guard let now = WindowInspector.frame(of: start.id), now.size == start.frame.size,
                  hypot(now.minX - start.frame.minX, now.minY - start.frame.minY) > 4,
                  isIgnored?(start.bundleID) != true else { return }
            isMovingWindow = true
        }
        let pointer = Displays.flip(NSEvent.mouseLocation)
        let display = Displays.fullFrames.first { $0.insetBy(dx: -1, dy: -1).contains(pointer) }
        zone = display.flatMap { SnapZones.layout(at: pointer, in: $0) }
        if let zone, let display, let frame = previewFrame?(zone, display) {
            preview.show(frame)
        } else {
            preview.hide()
        }
    }

    private func finish() {
        let snap = isMovingWindow ? zone.flatMap { zone in start.map { (zone, $0) } } : nil
        reset()
        guard let (zone, window) = snap else { return }
        // Let the app finish its own handling of the drag first.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in self?.onSnap?(zone, window) }
    }

    private func reset() {
        start = nil
        pressedAt = nil
        isMovingWindow = false
        zone = nil
        preview.hide()
    }
}

/// Translucent outline showing where the window will go.
@MainActor
private final class SnapPreview {
    private lazy var panel: NSPanel = {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        let box = NSBox()
        box.boxType = .custom
        box.cornerRadius = 10
        box.borderWidth = 2
        box.borderColor = .controlAccentColor
        box.fillColor = .controlAccentColor.withAlphaComponent(0.25)
        panel.contentView = box
        return panel
    }()

    func show(_ frame: CGRect) {
        let frame = Displays.flip(frame)
        if panel.frame != frame { panel.setFrame(frame, display: true) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    func hide() { if panel.isVisible { panel.orderOut(nil) } }
}
