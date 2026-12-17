import AppKit
import SwiftUI

/// The settings window, with the standard toolbar tabs of macOS settings windows.
@MainActor
final class SettingsWindow {
    static let paneSize = NSSize(width: 800, height: 690)

    private let window: NSWindow

    init(model: AppModel) {
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar
        func add(_ title: String, _ symbol: String, _ pane: some View) {
            let controller = NSHostingController(rootView: pane.frame(width: Self.paneSize.width, height: Self.paneSize.height))
            controller.title = title
            controller.preferredContentSize = Self.paneSize
            let item = NSTabViewItem(viewController: controller)
            item.label = title
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            tabs.addTabViewItem(item)
        }
        add("General", "gearshape", GeneralPane(model: model))
        add("Commands", "rectangle.split.2x1", CommandsPane(model: model))
        add("Ignored Apps", "nosign", IgnoredAppsPane(model: model))

        window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.setContentSize(Self.paneSize)
        window.collectionBehavior = .moveToActiveSpace
    }

    func show() {
        if !window.isVisible { centerOnCurrentDisplay() }
        NSApp.comeToFront()
        window.makeKeyAndOrderFront(nil)
        // Visible even if macOS does not let WindRunner become the active app.
        window.orderFrontRegardless()
    }

    /// The display with the pointer is the one where the user just opened the menu.
    private func centerOnCurrentDisplay() {
        let pointer = NSEvent.mouseLocation
        guard let area = (NSScreen.screens.first { $0.frame.contains(pointer) } ?? .main)?.visibleFrame else { return }
        let size = window.frame.size
        window.setFrameOrigin(NSPoint(x: area.midX - size.width / 2, y: max(area.minY, area.midY - size.height / 2)))
    }
}

extension NSApplication {
    /// Makes WindRunner the active app.
    ///
    /// The newer `activate()` is only a request. macOS often declines it for a menu bar app, and then new
    /// windows open behind those of the active app.
    func comeToFront() { activate(ignoringOtherApps: true) }
}
