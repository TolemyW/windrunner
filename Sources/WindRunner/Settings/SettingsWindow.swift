import AppKit
import SwiftUI

/// The settings window, with the standard toolbar tabs of macOS settings windows.
@MainActor
final class SettingsWindow {
    static let paneSize = NSSize(width: 720, height: 600)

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
        window.center()
    }

    func show() {
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }
}
