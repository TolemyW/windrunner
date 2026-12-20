import AppKit
import WindRunnerCore

/// Moves windows by running a helper shortcut through Shortcuts Events, Apple's scripting interface
/// for running shortcuts in the background. WindRunner itself needs no Accessibility access.
@MainActor
struct ShortcutsBackend: WindowBackend {
    let shortcutName: String

    /// The helper moves and resizes in one step, so `place` is not used.
    func apply(_ frame: CGRect, to window: TargetWindow, place: (CGSize) -> CGRect) throws -> CGRect? {
        try move(window, to: frame)
        return WindowInspector.frame(of: window.id)
    }

    private func move(_ window: TargetWindow, to frame: CGRect) throws {
        let script = "tell application \"Shortcuts Events\" to run shortcut \(Self.quoted(shortcutName)) "
            + "with input \(Self.quoted(HelperShortcut.input(for: frame)))"
        var previous: CGSize?
        var failure: BackendError?
        for _ in 1...3 {
            do {
                try Self.run(script, shortcutName: shortcutName)
                failure = nil
            } catch BackendError.shortcutFailed(let code) {
                // Resizing can fail while the window is still settling after the move.
                failure = .shortcutFailed(code: code)
                pause(0.15)
                continue
            }
            // Moving between displays sometimes leaves the old size behind; run again if so.
            guard let size = unsettledSize(of: window.id, wanted: frame.size) else { return }
            if size == previous { return } // Unchanged by the retry: the app limits its own size.
            previous = size
        }
        if let failure { throw failure }
    }

    static func isInstalled(_ name: String) throws -> Bool {
        let script = "tell application \"Shortcuts Events\" to return exists shortcut \(quoted(name))"
        return try run(script, shortcutName: name).booleanValue
    }

    /// Waits up to 0.3 s. Returns `nil` once the window has the wanted size, otherwise its current size.
    /// The height tolerance is larger because the menu bar can take a strip of the display.
    private func unsettledSize(of id: CGWindowID, wanted: CGSize) -> CGSize? {
        var size = wanted
        for _ in 0..<6 {
            guard let frame = WindowInspector.frame(of: id) else { return nil }
            size = frame.size
            if abs(size.width - wanted.width) <= 12 && abs(size.height - wanted.height) <= 40 { return nil }
            pause(0.05)
        }
        return size
    }

    private func pause(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }

    private static func quoted(_ text: String) -> String {
        "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    @discardableResult
    private static func run(_ source: String, shortcutName: String) throws -> NSAppleEventDescriptor {
        var error: NSDictionary?
        let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let result, error == nil { return result }
        switch (error?[NSAppleScript.errorNumber] as? Int) ?? 0 {
        case -1743: throw BackendError.automationDenied
        case -1728: throw BackendError.shortcutMissing(name: shortcutName)
        case let code: throw BackendError.shortcutFailed(code: code)
        }
    }
}

/// Creates the helper shortcut and hands it to the Shortcuts app, where the user confirms adding it.
enum HelperShortcutInstaller {
    struct SigningError: LocalizedError {
        let output: String
        var errorDescription: String? { "The helper shortcut could not be signed. \(output)" }
    }

    /// macOS only imports signed shortcuts. `shortcuts sign` uses an Apple service, so this needs a
    /// network connection. The file contains the four window actions and nothing about the user.
    static func makeSignedFile(named name: String) async throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("WindRunner-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let unsigned = folder.appendingPathComponent("unsigned.shortcut")
        let signed = folder.appendingPathComponent(name.replacingOccurrences(of: "/", with: "-") + ".shortcut")
        try HelperShortcut.workflowData().write(to: unsigned)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
        process.arguments = ["sign", "--mode", "anyone", "--input", unsigned.path, "--output", signed.path]
        let pipe = Pipe()
        process.standardError = pipe
        process.standardOutput = FileHandle.nullDevice
        let output = try await withCheckedThrowingContinuation { (done: CheckedContinuation<Data, Error>) in
            DispatchQueue.global().async {
                do {
                    try process.run()
                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    process.waitUntilExit()
                    done.resume(returning: data)
                } catch { done.resume(throwing: error) }
            }
        }
        try? FileManager.default.removeItem(at: unsigned)
        guard process.terminationStatus == 0, FileManager.default.fileExists(atPath: signed.path) else {
            throw SigningError(output: String(decoding: output, as: UTF8.self))
        }
        return signed
    }
}
