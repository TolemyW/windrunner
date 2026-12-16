import AppKit
import WindRunnerCore

/// Runs a single command from a script or terminal instead of starting the menu bar app.
/// macOS then checks the permissions of the app that launched it, such as Terminal.
@MainActor
enum CommandLineTool {
    static let usage = """
        Usage: WindRunner [option]

        Without options, starts the menu bar app.

          --run <command>      Run a command on the front window, then exit
          --mode <mode>        With --run: "shortcuts" or "accessibility" (default: from settings)
          --shortcut <name>    With --run: name of the helper shortcut (default: from settings)
          --list               List command identifiers
          --status             Show the mode, permission and displays
          --version            Show the version
          --help               Show this help
        """

    /// Returns an exit code, or `nil` to start the app.
    static func run(_ arguments: [String]) -> Int32? {
        func value(after option: String) -> String? {
            arguments.firstIndex(of: option).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
        }
        func fail(_ message: String) -> Int32 {
            FileHandle.standardError.write(Data("windrunner: \(message)\n".utf8))
            return 1
        }
        guard let option = arguments.first(where: { $0.hasPrefix("--") }) else { return nil }
        let model = AppModel(defaults: AppInfo.defaults, isLive: false)

        switch option {
        case "--help": print(usage)
        case "--version": print(AppInfo.version)
        case "--list": model.settings.commands.forEach { print($0.id.padding(toLength: 20, withPad: " ", startingAt: 0), $0.name) }
        case "--status":
            print("mode:", model.settings.mode.rawValue)
            print("accessibility:", AccessibilityPermission.status)
            print("displays:", model.engine.displays.map { "\(Int($0.width))x\(Int($0.height))@\(Int($0.minX)),\(Int($0.minY))" }.joined(separator: " "))
        case "--run", "--mode", "--shortcut":
            guard let id = value(after: "--run") else { return fail("--run needs a command; see --list") }
            guard let command = model.command(id) else { return fail("unknown command “\(id)”; see --list") }
            if arguments.contains("--mode") {
                guard let mode = value(after: "--mode").flatMap(ControlMode.init) else { return fail("--mode must be shortcuts or accessibility") }
                model.settings.mode = mode
            }
            if let name = value(after: "--shortcut") { model.settings.shortcutName = name }
            guard model.run(command) else { return fail(model.lastError ?? "“\(id)” does not apply to the front window") }
        default: return fail("unknown option \(option)\n\n\(usage)")
        }
        return 0
    }
}

enum AppInfo {
    static let bundleID = "io.github.tolemyw.windrunner"
    /// The app's settings, also when the bare executable runs outside the app bundle.
    static var defaults: UserDefaults {
        Bundle.main.bundleIdentifier == bundleID ? .standard : UserDefaults(suiteName: bundleID) ?? .standard
    }
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "development" }
}
