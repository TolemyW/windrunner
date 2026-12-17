import AppKit
import WindRunnerCore

/// The menu bar item and its menu, rebuilt each time it opens.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let model: AppModel
    private let openSettings: () -> Void
    private var item: NSStatusItem?

    init(model: AppModel, openSettings: @escaping () -> Void) {
        self.model = model
        self.openSettings = openSettings
        super.init()
        updateVisibility()
    }

    func updateVisibility() {
        if model.settings.hideMenuBarIcon {
            item.map(NSStatusBar.system.removeStatusItem)
            item = nil
        } else if item == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            item.button?.image = CommandIcon.menuBar
            item.button?.setAccessibilityLabel("WindRunner")
            let menu = NSMenu()
            menu.autoenablesItems = false
            menu.delegate = self
            item.menu = menu
            self.item = item
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let window = WindowInspector.frontWindow()

        if let error = model.lastError {
            let item = add("Last Command Failed…", to: menu, symbol: "exclamationmark.triangle", action: #selector(showSettings))
            item.toolTip = error
            menu.addItem(.separator())
        }

        var group: Int?
        for command in model.settings.commands where command.showInMenu {
            if let group, group != command.group { menu.addItem(.separator()) }
            group = command.group
            let item = add(command.name, to: menu, image: CommandIcon.image(for: command.action), action: #selector(runCommand))
            item.representedObject = command.id
            item.isEnabled = model.canRun(command, on: window)
            if let hotkey = command.hotkey { item.show(hotkey) }
        }

        menu.addItem(.separator())
        add("Settings…", to: menu, symbol: "gearshape", action: #selector(showSettings))
        if let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier {
            menu.addItem(.separator())
            let item = add("Ignore “\(app.localizedName ?? id)”", to: menu, symbol: "minus.circle", action: #selector(toggleIgnored))
            item.representedObject = id
            item.state = model.isIgnored(id) ? .on : .off
        }
        menu.addItem(.separator())
        add("Help", to: menu, symbol: "questionmark.circle", action: #selector(showHelp))
        add("About WindRunner", to: menu, symbol: "info.circle", action: #selector(showAbout))
        menu.addItem(.separator())
        add("Quit WindRunner", to: menu, symbol: "xmark.circle", action: #selector(quit))
    }

    @discardableResult
    private func add(_ title: String, to menu: NSMenu, symbol: String? = nil, image: NSImage? = nil, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.image = image ?? symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
        menu.addItem(item)
        return item
    }

    @objc private func runCommand(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, let command = model.command(id) else { return }
        // Wait until the menu has closed, so the app's window is in front again.
        DispatchQueue.main.async { self.model.run(command) }
    }

    @objc private func toggleIgnored(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? String { model.toggleIgnored(id) }
    }

    @objc private func showSettings() { openSettings() }
    @objc private func showHelp() { NSWorkspace.shared.open(URL(string: "https://github.com/TolemyW/windrunner#readme")!) }
    @objc private func showAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)
    }
    @objc private func quit() { NSApp.terminate(nil) }
}

private extension NSMenuItem {
    /// Displays a shortcut next to the title. The global shortcut itself is handled by `HotkeyCenter`.
    @MainActor func show(_ hotkey: Hotkey) {
        let special: [UInt32: Int] = [
            Hotkey.Key.left: NSLeftArrowFunctionKey, Hotkey.Key.right: NSRightArrowFunctionKey,
            Hotkey.Key.up: NSUpArrowFunctionKey, Hotkey.Key.down: NSDownArrowFunctionKey,
        ]
        if let code = special[hotkey.keyCode], let scalar = UnicodeScalar(code) {
            keyEquivalent = String(Character(scalar))
        } else if hotkey.layoutIndependentKeyName == nil, hotkey.keyName.count == 1 {
            keyEquivalent = hotkey.keyName.lowercased()
        } else {
            toolTip = hotkey.displayString
            return
        }
        var flags: NSEvent.ModifierFlags = []
        if hotkey.modifiers.contains(.control) { flags.insert(.control) }
        if hotkey.modifiers.contains(.option) { flags.insert(.option) }
        if hotkey.modifiers.contains(.shift) { flags.insert(.shift) }
        if hotkey.modifiers.contains(.command) { flags.insert(.command) }
        keyEquivalentModifierMask = flags
    }
}

/// Small template icons that show what a command does.
@MainActor
enum CommandIcon {
    static func image(for action: WindowAction) -> NSImage? {
        switch action {
        case .tile(let unit): tile(unit)
        case .moveToDisplay(let offset): symbol(offset > 0 ? "arrow.right.square" : "arrow.left.square")
        case .center: symbol("dot.squareshape")
        case .restore: symbol("arrow.uturn.backward.square")
        }
    }

    /// The app icon's motif: a window, and the trail it leaves.
    static let menuBar: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor.black.setFill()
            for bar in [NSRect(x: 1.5, y: 3, width: 6.5, height: 12), NSRect(x: 9.5, y: 3, width: 7, height: 3),
                        NSRect(x: 9.5, y: 7.5, width: 5.5, height: 3), NSRect(x: 9.5, y: 12, width: 4, height: 3)] {
                NSBezierPath(roundedRect: bar, xRadius: 1.3, yRadius: 1.3).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }()

    private static func symbol(_ name: String) -> NSImage? { NSImage(systemSymbolName: name, accessibilityDescription: nil) }

    private static func tile(_ unit: UnitRect) -> NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 14), flipped: true) { bounds in
            NSColor.black.withAlphaComponent(0.55).setStroke()
            let outline = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.6, dy: 0.6), xRadius: 3, yRadius: 3)
            outline.lineWidth = 1.2
            outline.stroke()
            let area = bounds.insetBy(dx: 2.5, dy: 2.5)
            NSColor.black.setFill()
            NSBezierPath(roundedRect: NSRect(x: area.minX + unit.x * area.width, y: area.minY + unit.y * area.height,
                                             width: unit.width * area.width, height: unit.height * area.height),
                         xRadius: 1, yRadius: 1).fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}
