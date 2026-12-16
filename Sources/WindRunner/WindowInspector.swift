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
    static func frontWindow() -> TargetWindow? {
        guard let app = NSWorkspace.shared.frontmostApplication,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else { return nil }
        for info in list {
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  (info[kCGWindowOwnerPID as String] as? pid_t) == app.processIdentifier,
                  let id = info[kCGWindowNumber as String] as? CGWindowID,
                  let frame = frame(in: info), frame.width >= 40, frame.height >= 40 else { continue }
            return TargetWindow(id: id, pid: app.processIdentifier, bundleID: app.bundleIdentifier,
                                appName: app.localizedName ?? "This app", frame: frame)
        }
        return nil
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
