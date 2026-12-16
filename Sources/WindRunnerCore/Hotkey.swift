/// Modifier keys, using the same bit values as Carbon's `RegisterEventHotKey`.
public struct HotkeyModifiers: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }

    public static let command = HotkeyModifiers(rawValue: 1 << 8)
    public static let shift = HotkeyModifiers(rawValue: 1 << 9)
    public static let option = HotkeyModifiers(rawValue: 1 << 11)
    public static let control = HotkeyModifiers(rawValue: 1 << 12)

    /// Symbols in the order macOS menus use.
    public var symbols: String {
        var result = ""
        if contains(.control) { result += "⌃" }
        if contains(.option) { result += "⌥" }
        if contains(.shift) { result += "⇧" }
        if contains(.command) { result += "⌘" }
        return result
    }
}

/// A global keyboard shortcut, identified by virtual key code.
public struct Hotkey: Codable, Hashable, Sendable {
    public var keyCode: UInt32
    public var modifiers: HotkeyModifiers

    public init(keyCode: UInt32, modifiers: HotkeyModifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    public enum Key {
        public static let left: UInt32 = 123
        public static let right: UInt32 = 124
        public static let down: UInt32 = 125
        public static let up: UInt32 = 126
        public static let escape: UInt32 = 53
        public static let delete: UInt32 = 51
    }

    private static let functionKeys: [UInt32: String] = [
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9",
        109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17",
        79: "F18", 80: "F19", 90: "F20",
    ]

    private static let namedKeys: [UInt32: String] = [
        Key.left: "←", Key.right: "→", Key.down: "↓", Key.up: "↑", 36: "↩", 48: "⇥", 49: "Space",
        Key.delete: "⌫", Key.escape: "⎋", 76: "⌤", 115: "↖", 116: "⇞", 117: "⌦", 119: "↘", 121: "⇟",
    ]

    /// Name for keys that do not depend on the keyboard layout; `nil` for ordinary character keys.
    public var layoutIndependentKeyName: String? {
        Self.namedKeys[keyCode] ?? Self.functionKeys[keyCode]
    }

    /// Plain typing must never be captured, so a character key needs ⌃, ⌥ or ⌘.
    public var isValid: Bool {
        Self.functionKeys[keyCode] != nil || !modifiers.isDisjoint(with: [.control, .option, .command])
    }
}
