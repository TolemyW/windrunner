import Foundation

/// How WindRunner moves windows.
public enum ControlMode: String, Codable, CaseIterable, Sendable {
    /// Through Apple's Shortcuts app. Needs Automation access to Shortcuts Events only.
    case shortcuts
    /// Directly through the Accessibility API. Faster, but needs the Accessibility permission.
    case accessibility
}

public struct Settings: Codable, Equatable, Sendable {
    public static let defaultShortcutName = "WindRunner"
    public static let marginRange: ClosedRange<Double> = 0...32

    public var mode: ControlMode = .shortcuts
    public var commands: [WindowCommand] = WindowCommand.defaults
    /// Bundle identifiers of apps WindRunner leaves alone.
    public var ignoredApps: [String] = []
    public var margin: Double = 0
    public var tightEdges = false
    public var repeatAcrossDisplays = true
    public var snapByDragging = false
    public var hideMenuBarIcon = false
    /// Name of the helper shortcut used in `.shortcuts` mode.
    public var shortcutName = Settings.defaultShortcutName

    public init() {}

    // Every key is optional when reading, so settings from older versions keep loading.
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let base = Settings()
        mode = try values.decodeIfPresent(ControlMode.self, forKey: .mode) ?? base.mode
        commands = try values.decodeIfPresent([WindowCommand].self, forKey: .commands) ?? base.commands
        ignoredApps = try values.decodeIfPresent([String].self, forKey: .ignoredApps) ?? base.ignoredApps
        margin = try values.decodeIfPresent(Double.self, forKey: .margin) ?? base.margin
        tightEdges = try values.decodeIfPresent(Bool.self, forKey: .tightEdges) ?? base.tightEdges
        repeatAcrossDisplays = try values.decodeIfPresent(Bool.self, forKey: .repeatAcrossDisplays)
            ?? base.repeatAcrossDisplays
        snapByDragging = try values.decodeIfPresent(Bool.self, forKey: .snapByDragging) ?? base.snapByDragging
        hideMenuBarIcon = try values.decodeIfPresent(Bool.self, forKey: .hideMenuBarIcon) ?? base.hideMenuBarIcon
        shortcutName = try values.decodeIfPresent(String.self, forKey: .shortcutName) ?? base.shortcutName
        normalize()
    }

    /// Brings stored commands in line with this version: built-in names come from the app, the user's
    /// layouts, shortcuts and visibility are kept, and custom commands follow at the end.
    mutating func normalize() {
        let stored = Dictionary(commands.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let builtIn = WindowCommand.defaults.map { command in
            var command = command
            if let saved = stored[command.id] {
                command.hotkey = saved.hotkey
                command.showInMenu = saved.showInMenu
                // Only layouts can be changed; what the other commands do is fixed.
                if case .tile = command.action, case .tile(let unit) = saved.action, unit.isUsable { command.action = saved.action }
            }
            return command
        }
        commands = builtIn + commands.filter(\.isCustom)
        margin = min(max(margin, Self.marginRange.lowerBound), Self.marginRange.upperBound)
    }

    /// The command already using `hotkey`, other than `id`.
    public func conflict(for hotkey: Hotkey, excluding id: String) -> WindowCommand? {
        commands.first { $0.id != id && $0.hotkey == hotkey }
    }
}
