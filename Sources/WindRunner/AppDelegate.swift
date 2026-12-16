import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel()
    private var statusMenu: StatusMenu?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = Self.makeMainMenu()
        let isFirstLaunch = model.isFirstLaunch
        let menu = StatusMenu(model: model) { [weak self] in self?.showSettings() }
        statusMenu = menu
        model.onSettingsChange = { menu.updateVisibility() }
        model.start()
        if isFirstLaunch { showSettings() }
    }

    /// Opening the app again is the way back to the settings when the menu bar icon is hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return false
    }

    private func showSettings() {
        if settingsWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model)))
            window.title = "WindRunner Settings"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    /// Not visible for a menu bar app, but needed for ⌘W and for editing text fields.
    private static func makeMainMenu() -> NSMenu {
        func submenu(_ title: String, _ items: [(String, Selector, String)]) -> NSMenuItem {
            let menu = NSMenu(title: title)
            for (title, action, key) in items { menu.addItem(withTitle: title, action: action, keyEquivalent: key) }
            let item = NSMenuItem()
            item.submenu = menu
            return item
        }
        let main = NSMenu()
        main.addItem(submenu("WindRunner", [("Quit WindRunner", #selector(NSApplication.terminate), "q")]))
        main.addItem(submenu("Edit", [
            ("Cut", #selector(NSText.cut), "x"), ("Copy", #selector(NSText.copy), "c"),
            ("Paste", #selector(NSText.paste), "v"), ("Select All", #selector(NSText.selectAll), "a"),
        ]))
        main.addItem(submenu("Window", [("Close", #selector(NSWindow.performClose), "w")]))
        return main
    }
}
