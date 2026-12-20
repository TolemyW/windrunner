import AppKit
import ApplicationServices
import WindRunnerCore

/// Moves windows directly with the Accessibility API.
@MainActor
struct AccessibilityBackend: WindowBackend {
    func apply(_ frame: CGRect, to window: TargetWindow, place: (CGSize) -> CGRect) throws -> CGRect? {
        let app = AXUIElementCreateApplication(window.pid)
        AXUIElementSetMessagingTimeout(app, 1)
        let element = try find(window, in: app)

        if boolean(element, "AXFullScreen") == true { throw BackendError.unsupportedWindow(app: window.appName) }

        // Apps in "enhanced" mode, used by some assistive tools, animate or ignore frame changes.
        let enhanced = "AXEnhancedUserInterface"
        let wasEnhanced = boolean(app, enhanced) == true
        if wasEnhanced { AXUIElementSetAttributeValue(app, enhanced as CFString, kCFBooleanFalse) }
        defer { if wasEnhanced { AXUIElementSetAttributeValue(app, enhanced as CFString, kCFBooleanTrue) } }

        // Size, position, size: the first resize makes room for the move, the second corrects a size
        // that was limited by the display the window came from. A window that stayed larger than asked
        // has a minimum size, so it goes where it fits. Some apps resize a moment later and still report
        // the old size, so the size is only used once it has changed.
        _ = set(size: frame.size, on: element)
        let newSize = self.frame(of: element).map(\.size).flatMap { size in
            abs(size.width - window.frame.width) > 1 || abs(size.height - window.frame.height) > 1 ? size : nil
        }
        let origin = newSize.map { place($0).origin } ?? frame.origin
        let moved = set(position: origin, on: element)
        let resized = set(size: frame.size, on: element)
        if moved == .apiDisabled || resized == .apiDisabled {
            throw BackendError.accessibilityDenied(app: window.appName)
        }
        if moved != .success && resized != .success { throw BackendError.unsupportedWindow(app: window.appName) }
        return self.frame(of: element)
    }

    /// The frame of the window that has keyboard focus in the app with `pid`, if it can be read.
    static func focusedWindowFrame(of pid: pid_t) -> CGRect? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &focused) == .success,
              let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
        return AccessibilityBackend().frame(of: unsafeDowncast(focused, to: AXUIElement.self))
    }

    private func find(_ window: TargetWindow, in app: AXUIElement) throws -> AXUIElement {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value)
        if status == .apiDisabled { throw BackendError.accessibilityDenied(app: window.appName) }
        let windows = value as? [AXUIElement] ?? []
        if let match = windows.first(where: { isSame(self.frame(of: $0), window.frame) }) { return match }

        var focused: CFTypeRef?
        if AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &focused) == .success,
           let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() {
            return unsafeDowncast(focused, to: AXUIElement.self)
        }
        throw BackendError.unsupportedWindow(app: window.appName)
    }

    private func isSame(_ a: CGRect?, _ b: CGRect) -> Bool {
        guard let a else { return false }
        return abs(a.minX - b.minX) < 2 && abs(a.minY - b.minY) < 2
            && abs(a.width - b.width) < 2 && abs(a.height - b.height) < 2
    }

    private func frame(of element: AXUIElement) -> CGRect? {
        var origin = CGPoint.zero, size = CGSize.zero
        guard let position = axValue(element, kAXPositionAttribute), let extent = axValue(element, kAXSizeAttribute),
              AXValueGetValue(position, .cgPoint, &origin), AXValueGetValue(extent, .cgSize, &size) else { return nil }
        return CGRect(origin: origin, size: size)
    }

    private func axValue(_ element: AXUIElement, _ attribute: String) -> AXValue? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        return unsafeDowncast(value, to: AXValue.self)
    }

    private func boolean(_ element: AXUIElement, _ attribute: String) -> Bool? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value as? Bool
    }

    private func set(position: CGPoint, on element: AXUIElement) -> AXError {
        var position = position
        guard let value = AXValueCreate(.cgPoint, &position) else { return .failure }
        return AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, value)
    }

    private func set(size: CGSize, on element: AXUIElement) -> AXError {
        var size = size
        guard let value = AXValueCreate(.cgSize, &size) else { return .failure }
        return AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, value)
    }
}

/// Accessibility permission checks.
///
/// macOS 27.3 can grant access per target app. Its option keys are looked up at run time, so
/// WindRunner still builds with older SDKs and runs on older systems.
@MainActor
enum AccessibilityPermission {
    enum Status { case all, selectedApps, none }

    private static let promptKey = "AXTrustedCheckOptionPrompt"
    private static let targetKey = constant("kAXTrustedCheckOptionTargetBundleIdentifier")
    private static let allApps = constant("kAXTrustedCheckTargetAllApplications")

    static var status: Status {
        guard AXIsProcessTrusted() else { return .none }
        guard let targetKey, let allApps else { return .all }
        return AXIsProcessTrustedWithOptions([targetKey: allApps] as CFDictionary) ? .all : .selectedApps
    }

    /// Asks for access to one app where macOS supports it, otherwise to all apps.
    static func request(for bundleID: String? = nil) {
        var options: [String: Any] = [promptKey: true]
        if let targetKey, let target = bundleID ?? allApps { options[targetKey] = target }
        _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    static func openSystemSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }

    private static func constant(_ name: String) -> String? {
        let anyImage = UnsafeMutableRawPointer(bitPattern: -2) // RTLD_DEFAULT
        guard let symbol = dlsym(anyImage, name) else { return nil }
        return symbol.load(as: Unmanaged<CFString>?.self)?.takeUnretainedValue() as String?
    }
}
