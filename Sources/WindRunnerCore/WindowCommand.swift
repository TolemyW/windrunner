/// What a command does to the front window.
public enum WindowAction: Codable, Hashable, Sendable {
    /// Fill a fraction of the current display.
    case tile(UnitRect)
    /// Move to another display, counted left to right and wrapping around.
    case moveToDisplay(offset: Int)
    /// Centre the window without resizing it.
    case center
    /// Return to the frame the window had before WindRunner first changed it.
    case restore
}

/// A user-visible command with its shortcut and menu settings.
public struct WindowCommand: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public var name: String
    public var action: WindowAction
    public var hotkey: Hotkey?
    public var showInMenu: Bool
    /// Commands with the same group are shown together, separated from other groups.
    public var group: Int

    public init(id: String, name: String, action: WindowAction, hotkey: Hotkey? = nil,
                showInMenu: Bool = true, group: Int) {
        self.id = id
        self.name = name
        self.action = action
        self.hotkey = hotkey
        self.showInMenu = showInMenu
        self.group = group
    }

    static let customPrefix = "custom."
    static let customGroup = 100

    public var isCustom: Bool { id.hasPrefix(Self.customPrefix) }

    public enum Side: Sendable { case left, right }

    /// For Left and Right: the direction in which repeating the command continues.
    public var side: Side? {
        switch id {
        case "left": .left
        case "right": .right
        default: nil
        }
    }

    /// The layout a built-in command comes with, if the user has changed it.
    public var changedFrom: WindowAction? {
        guard let standard = Self.defaults.first(where: { $0.id == id })?.action, standard != action else { return nil }
        return standard
    }

    public static func custom(id: String, name: String, rect: UnitRect) -> WindowCommand {
        WindowCommand(id: customPrefix + id, name: name, action: .tile(rect), group: customGroup)
    }

    public static let defaults: [WindowCommand] = {
        func key(_ code: UInt32, _ modifiers: HotkeyModifiers) -> Hotkey { Hotkey(keyCode: code, modifiers: modifiers) }
        let tiling: HotkeyModifiers = [.control, .option]
        let display: HotkeyModifiers = [.control, .command]
        return [
            .init(id: "left", name: "Left", action: .tile(.leftHalf), hotkey: key(Hotkey.Key.left, tiling), group: 0),
            .init(id: "right", name: "Right", action: .tile(.rightHalf), hotkey: key(Hotkey.Key.right, tiling), group: 0),
            .init(id: "top", name: "Top", action: .tile(.topHalf), showInMenu: false, group: 0),
            .init(id: "bottom", name: "Bottom", action: .tile(.bottomHalf), showInMenu: false, group: 0),

            .init(id: "top-left", name: "Top Left", action: .tile(.topLeft), showInMenu: false, group: 1),
            .init(id: "top-right", name: "Top Right", action: .tile(.topRight), showInMenu: false, group: 1),
            .init(id: "bottom-left", name: "Bottom Left", action: .tile(.bottomLeft), showInMenu: false, group: 1),
            .init(id: "bottom-right", name: "Bottom Right", action: .tile(.bottomRight), showInMenu: false, group: 1),

            .init(id: "left-third", name: "Left Third", action: .tile(.columns(0, 1, of: 3)), group: 2),
            .init(id: "center-third", name: "Center Third", action: .tile(.columns(1, 2, of: 3)), group: 2),
            .init(id: "right-third", name: "Right Third", action: .tile(.columns(2, 3, of: 3)), group: 2),

            .init(id: "left-two-thirds", name: "Left Two Thirds", action: .tile(.columns(0, 2, of: 3)),
                  showInMenu: false, group: 3),
            .init(id: "center-two-thirds", name: "Center Two Thirds", action: .tile(.columns(1, 5, of: 6)),
                  showInMenu: false, group: 3),
            .init(id: "right-two-thirds", name: "Right Two Thirds", action: .tile(.columns(1, 3, of: 3)),
                  showInMenu: false, group: 3),

            .init(id: "next-display", name: "Next Display", action: .moveToDisplay(offset: 1),
                  hotkey: key(Hotkey.Key.right, display), group: 4),
            .init(id: "previous-display", name: "Previous Display", action: .moveToDisplay(offset: -1),
                  hotkey: key(Hotkey.Key.left, display), group: 4),

            .init(id: "center-part", name: "Center Part",
                  action: .tile(UnitRect(x: 1.0 / 12, y: 1.0 / 12, width: 10.0 / 12, height: 10.0 / 12)),
                  hotkey: key(Hotkey.Key.down, tiling), group: 5),
            .init(id: "maximize", name: "Maximize", action: .tile(.full), hotkey: key(Hotkey.Key.up, tiling), group: 5),
            .init(id: "center", name: "Center", action: .center, showInMenu: false, group: 5),
            .init(id: "restore", name: "Restore", action: .restore, group: 5),
        ]
    }()
}
