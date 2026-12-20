import AppKit
import WindRunnerCore

/// The window a command acts on.
struct TargetWindow {
    let id: CGWindowID
    let pid: pid_t
    let bundleID: String?
    let appName: String
    let frame: CGRect
}

/// Reads window positions from the window server. This needs no permission; window titles, which
/// would need Screen Recording access, are never requested.
@MainActor
enum WindowInspector {
    /// The frontmost app's topmost window.
    static func frontWindow() -> TargetWindow? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        return windows().first { $0.pid == app.processIdentifier }
    }

    /// The frontmost app's window with `frame`, such as the one that has keyboard focus.
    static func frontWindow(matching frame: CGRect) -> TargetWindow? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        return windows().first {
            $0.pid == app.processIdentifier && abs($0.frame.minX - frame.minX) < 2 && abs($0.frame.minY - frame.minY) < 2
                && abs($0.frame.width - frame.width) < 2 && abs($0.frame.height - frame.height) < 2
        }
    }

    /// The topmost window at `point`, such as the one a drag started on.
    static func window(at point: CGPoint) -> TargetWindow? {
        windows().first { $0.frame.contains(point) }
    }

    /// Normal windows, front to back. Skips small and fully transparent ones, which some apps keep as
    /// helpers above their real windows.
    private static func windows() -> [TargetWindow] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else { return [] }
        return list.compactMap { info in
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                  let id = info[kCGWindowNumber as String] as? CGWindowID,
                  let frame = frame(in: info), frame.width >= 40, frame.height >= 40 else { return nil }
            let app = NSRunningApplication(processIdentifier: pid)
            return TargetWindow(id: id, pid: pid, bundleID: app?.bundleIdentifier,
                                appName: app?.localizedName ?? "This app", frame: frame)
        }
    }

    static func frame(of id: CGWindowID) -> CGRect? {
        let list = CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]]
        return list?.first.flatMap(frame(in:))
    }

    private static func frame(in info: [String: Any]) -> CGRect? {
        guard let bounds = info[kCGWindowBounds as String] as? NSDictionary else { return nil }
        return CGRect(dictionaryRepresentation: bounds)
    }
}

/// Converts between AppKit coordinates (origin bottom-left) and window server coordinates (top-left).
@MainActor
enum Displays {
    private static var primaryTop: CGFloat { NSScreen.screens.first?.frame.maxY ?? 0 }

    static func flip(_ rect: CGRect) -> CGRect {
        CGRect(x: rect.minX, y: primaryTop - rect.maxY, width: rect.width, height: rect.height)
    }

    static func flip(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x, y: primaryTop - point.y) }

    /// Read on every use, so connecting or rearranging displays needs no setup.
    static var usableAreas: [CGRect] { NSScreen.screens.map { flip($0.visibleFrame) } }
    static var fullFrames: [CGRect] { NSScreen.screens.map { flip($0.frame) } }
}
