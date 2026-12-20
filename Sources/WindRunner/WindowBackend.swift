import CoreGraphics
import Foundation

/// Moves windows. There is one implementation per `ControlMode`.
@MainActor
protocol WindowBackend {
    /// Moves `window` to `frame`. Returns the frame the window ended up with, if it can be read: an
    /// app with a minimum size can stay larger than `frame`.
    ///
    /// A backend that resizes before it moves passes the size the window took to `place`, and moves
    /// it to the frame that returns.
    func apply(_ frame: CGRect, to window: TargetWindow, place: (CGSize) -> CGRect) throws -> CGRect?
}

enum BackendError: LocalizedError, Equatable {
    case accessibilityDenied(app: String)
    case unsupportedWindow(app: String)
    case automationDenied
    case shortcutMissing(name: String)
    case shortcutFailed(code: Int)

    var errorDescription: String? {
        switch self {
        case .accessibilityDenied(let app):
            "WindRunner is not allowed to control \(app). Allow it in System Settings › Privacy & Security."
        case .unsupportedWindow(let app):
            "\(app) does not let this window be moved or resized."
        case .automationDenied:
            "WindRunner is not allowed to control Shortcuts Events. Allow it in System Settings › Privacy & Security › Automation."
        case .shortcutMissing(let name):
            "The helper shortcut “\(name)” is not installed. Add it from WindRunner’s settings."
        case .shortcutFailed(let code):
            "The helper shortcut failed (error \(code))."
        }
    }
}
