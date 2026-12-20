import AppKit
import Observation
import ServiceManagement
import WindRunnerCore

/// Holds the settings and carries out commands.
@MainActor
@Observable
final class AppModel {
    enum HelperState { case unknown, missing, ready }

    private static let storageKey = "settings"
    private static let helperKey = "helperShortcutWorks"

    var settings: Settings { didSet { if settings != oldValue { settingsChanged() } } }
    /// Most recent problem, shown in the menu and in the settings window.
    private(set) var lastError: String?
    private(set) var failedHotkeys: Set<String> = []
    private(set) var isInstallingShortcut = false
    /// Remembered once the helper has worked, so that setup is not shown again after a restart.
    private(set) var helperState: HelperState {
        didSet { if isLive { defaults.set(helperState == .ready, forKey: Self.helperKey) } }
    }
    /// True after the helper shortcut was handed to the Shortcuts app, until it is found.
    private(set) var isWaitingForHelper = false
    private(set) var opensAtLogin = SMAppService.mainApp.status == .enabled

    /// True while the user records a shortcut, so that pressing an existing one does not run it.
    @ObservationIgnored var isRecordingHotkey = false { didSet { updateHotkeys() } }
    @ObservationIgnored var onSettingsChange: (() -> Void)?
    /// Called before a window is moved. On-screen messages must be gone by then, because the helper
    /// shortcut acts on whatever window is in front.
    @ObservationIgnored var onWillMove: (() -> Void)?
    /// Called when a command the user started did not work.
    @ObservationIgnored var onFailure: ((String) -> Void)?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let isLive: Bool
    @ObservationIgnored private let hotkeys = HotkeyCenter()
    @ObservationIgnored private let snapper = DragSnapper()
    @ObservationIgnored private var history = RestoreHistory()
    @ObservationIgnored private var minimumSizes = MinimumSizes()
    @ObservationIgnored private var lastFinished: TimeInterval = 0

    /// - Parameter isLive: False for one-off command line runs, which must neither save settings nor claim shortcuts.
    init(defaults: UserDefaults = .standard, isLive: Bool = true) {
        self.defaults = defaults
        self.isLive = isLive
        helperState = defaults.bool(forKey: Self.helperKey) ? .ready : .unknown
        let saved = defaults.data(forKey: Self.storageKey)
        settings = saved.flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } ?? Settings()
    }

    var isFirstLaunch: Bool { defaults.data(forKey: Self.storageKey) == nil }

    func start() {
        hotkeys.onPress = { [weak self] id, time in self?.hotkeyPressed(id, at: time) }
        snapper.isIgnored = { [weak self] in self?.isIgnored($0) ?? false }
        snapper.previewFrame = { [weak self] zone, display in self?.snapFrame(for: zone, on: display) }
        snapper.onSnap = { [weak self] zone, window in self?.snap(window, to: zone) }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.updateHotkeys() } }
        save()
        updateHotkeys()
        snapper.isEnabled = settings.snapByDragging
    }

    // MARK: Commands

    var engine: LayoutEngine {
        LayoutEngine(displays: Displays.usableAreas, margin: settings.margin, tightEdges: settings.tightEdges,
                     repeatAcrossDisplays: settings.repeatAcrossDisplays)
    }

    func command(_ id: String) -> WindowCommand? { settings.commands.first { $0.id == id } }

    /// The window commands act on. In Accessibility mode, the one with keyboard focus, so that a small
    /// window an app keeps above it is left alone; otherwise the frontmost app's topmost window.
    func frontWindow() -> TargetWindow? {
        if settings.mode == .accessibility, AccessibilityPermission.status != .none,
           let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier,
           let focused = AccessibilityBackend.focusedWindowFrame(of: pid),
           let window = WindowInspector.frontWindow(matching: focused) {
            return window
        }
        return WindowInspector.frontWindow()
    }

    func canRun(_ command: WindowCommand, on window: TargetWindow?) -> Bool {
        guard let window, !isIgnored(window.bundleID) else { return false }
        return engine.target(for: command.action, side: command.side, window: window.frame,
                             original: history.original(for: window.id)) != nil
    }

    @discardableResult
    func run(_ command: WindowCommand) -> Bool {
        guard let window = frontWindow(), !isIgnored(window.bundleID) else { return false }
        guard let frame = engine.target(for: command.action, side: command.side, window: window.frame,
                                        original: history.original(for: window.id)) else {
            NSSound.beep()
            return false
        }
        let ok = move(window, to: frame)
        if ok && command.action == .restore { history.forget(window: window.id) }
        return ok
    }

    private func hotkeyPressed(_ id: String, at time: TimeInterval) {
        guard let command = command(id) else { return }
        // With two displays, a queued second press would bring the window straight back.
        if case .moveToDisplay = command.action, time < lastFinished { return }
        run(command)
        lastFinished = ProcessInfo.processInfo.systemUptime
    }

    private func move(_ window: TargetWindow, to frame: CGRect) -> Bool {
        onWillMove?()
        do {
            let backend = backend, engine = engine
            // An app with a minimum size can end up larger than the layout. Keep it to the display
            // edge the layout touches, so none of it is off the display. A known minimum size places
            // it there in one move; otherwise it is moved again.
            let planned = engine.placed(frame, size: minimumSizes.size(for: window.id, wanted: frame.size))
            let place = { (size: CGSize) in engine.placed(frame, size: size) }
            // A frame equal to the old one may have been read before the app moved the window: skip it.
            if let actual = try backend.apply(planned, to: window, place: place), differs(actual, window.frame) {
                minimumSizes.record(window: window.id, wanted: frame.size, actual: actual.size)
                if let fitted = engine.fitted(actual, to: frame) {
                    let moved = TargetWindow(id: window.id, pid: window.pid, bundleID: window.bundleID,
                                             appName: window.appName, frame: actual)
                    _ = try backend.apply(fitted, to: moved, place: place)
                }
            }
            history.record(window: window.id, before: window.frame, after: WindowInspector.frame(of: window.id) ?? frame)
            lastError = nil
            if settings.mode == .shortcuts { helperState = .ready }
            return true
        } catch {
            lastError = error.localizedDescription
            switch error as? BackendError {
            case .accessibilityDenied: AccessibilityPermission.request(for: window.bundleID)
            case .shortcutMissing: helperState = .missing
            default: break
            }
            NSSound.beep()
            onFailure?(error.localizedDescription)
            return false
        }
    }

    private func differs(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) > 1 || abs(a.minY - b.minY) > 1 || abs(a.width - b.width) > 1 || abs(a.height - b.height) > 1
    }

    private var backend: any WindowBackend {
        switch settings.mode {
        case .shortcuts: ShortcutsBackend(shortcutName: settings.shortcutName)
        case .accessibility: AccessibilityBackend()
        }
    }

    // MARK: Drag to snap

    private func snapFrame(for zone: UnitRect, on display: CGRect) -> CGRect? {
        Displays.usableAreas.first { display.insetBy(dx: -1, dy: -1).contains($0) }.map { engine.frame(for: zone, in: $0) }
    }

    private func snap(_ window: TargetWindow, to zone: UnitRect) {
        let pointer = Displays.flip(NSEvent.mouseLocation)
        guard let display = Displays.fullFrames.first(where: { $0.insetBy(dx: -1, dy: -1).contains(pointer) }),
              let frame = snapFrame(for: zone, on: display) else { return }
        _ = move(window, to: frame)
    }

    // MARK: Ignored apps

    func isIgnored(_ bundleID: String?) -> Bool { bundleID.map(settings.ignoredApps.contains) ?? false }

    func toggleIgnored(_ bundleID: String) {
        if isIgnored(bundleID) {
            settings.ignoredApps.removeAll { $0 == bundleID }
        } else {
            settings.ignoredApps.append(bundleID)
        }
    }

    // MARK: Setup

    func installHelperShortcut() {
        isInstallingShortcut = true
        let name = settings.shortcutName
        Task {
            defer { isInstallingShortcut = false }
            do {
                NSWorkspace.shared.open(try await HelperShortcutInstaller.makeSignedFile(named: name))
                isWaitingForHelper = true
                lastError = nil
            } catch { lastError = error.localizedDescription }
        }
    }

    /// The first check makes macOS ask whether WindRunner may control Shortcuts Events.
    func checkHelperShortcut() {
        do {
            helperState = try ShortcutsBackend.isInstalled(settings.shortcutName) ? .ready : .missing
            if helperState == .ready { isWaitingForHelper = false }
            lastError = nil
        } catch {
            helperState = .unknown
            lastError = error.localizedDescription
        }
    }

    func setOpensAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch { lastError = error.localizedDescription }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }

    func restoreDefaults() {
        var fresh = Settings()
        fresh.mode = settings.mode
        fresh.shortcutName = settings.shortcutName
        settings = fresh
    }

    // MARK: Applying settings

    private func settingsChanged() {
        guard isLive else { return }
        save()
        updateHotkeys()
        snapper.isEnabled = settings.snapByDragging
        onSettingsChange?()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(settings) { defaults.set(data, forKey: Self.storageKey) }
    }

    /// Shortcuts are released while an ignored app is in front, so that app receives them instead.
    private func updateHotkeys() {
        if isRecordingHotkey || isIgnored(NSWorkspace.shared.frontmostApplication?.bundleIdentifier) {
            hotkeys.unregisterAll()
        } else {
            hotkeys.register(settings.commands)
            if failedHotkeys != hotkeys.failedCommandIDs { failedHotkeys = hotkeys.failedCommandIDs }
        }
    }
}
