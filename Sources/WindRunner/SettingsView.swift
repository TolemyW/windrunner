import SwiftUI
import WindRunnerCore

struct SettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        TabView {
            GeneralSettings(model: model).tabItem { Label("General", systemImage: "switch.2") }
            CommandSettings(model: model).tabItem { Label("Commands", systemImage: "command") }
            IgnoredAppSettings(model: model).tabItem { Label("Ignored Apps", systemImage: "minus.circle") }
        }
        .frame(width: 680, height: 560)
    }
}

// MARK: - General

private struct GeneralSettings: View {
    @Bindable var model: AppModel
    @State private var confirmsReset = false

    var body: some View {
        Form {
            Section("Window control") {
                Picker("Mode", selection: $model.settings.mode) {
                    Text("Shortcuts").tag(ControlMode.shortcuts)
                    Text("Accessibility").tag(ControlMode.accessibility)
                }
                .pickerStyle(.segmented)
                switch model.settings.mode {
                case .shortcuts: ShortcutsSetup(model: model)
                case .accessibility: AccessibilitySetup()
                }
                if let error = model.lastError {
                    Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                }
            }
            Section("General") {
                Toggle("Open at login", isOn: Binding(get: { model.opensAtLogin }, set: { model.setOpensAtLogin($0) }))
                Toggle(isOn: $model.settings.hideMenuBarIcon) {
                    Text("Hide menu bar icon")
                    Text("To get back here, open WindRunner again from Finder or Spotlight.")
                }
            }
            Section("Behavior") {
                Toggle(isOn: $model.settings.repeatAcrossDisplays) {
                    Text("Repeat Left or Right to continue on the next display")
                    Text("Applies when the window already fills that half.")
                }
                Toggle(isOn: $model.settings.snapByDragging) {
                    Text("Snap windows by dragging to display edges")
                    Text("Turn off macOS’s own edge tiling in System Settings › Desktop & Dock to avoid doing it twice.")
                }
            }
            Section("Spacing") {
                Stepper(value: $model.settings.margin, in: Settings.marginRange, step: 2) {
                    LabeledContent("Margin around windows", value: "\(Int(model.settings.margin)) pt")
                }
                Toggle("No margin along display edges", isOn: $model.settings.tightEdges)
                    .disabled(model.settings.margin == 0)
            }
            Section {
                Button("Restore Defaults…") { confirmsReset = true }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Restore all settings to their defaults?", isPresented: $confirmsReset) {
            Button("Restore Defaults", role: .destructive) { model.restoreDefaults() }
        } message: {
            Text("This removes custom commands, shortcuts and ignored apps. The control mode is kept.")
        }
    }
}

private struct ShortcutsSetup: View {
    let model: AppModel
    @State private var installed: Bool?

    var body: some View {
        Text("Runs a small helper shortcut to move windows. WindRunner needs no Accessibility access, only permission to run shortcuts. Each move takes about half a second.")
            .font(.callout).foregroundStyle(.secondary)
        LabeledContent("Helper shortcut “\(model.settings.shortcutName)”") {
            HStack {
                if let installed {
                    Label(installed ? "Installed" : "Not installed", systemImage: installed ? "checkmark.circle.fill" : "xmark.circle")
                        .foregroundStyle(installed ? .green : .secondary)
                }
                Button("Check") { installed = model.isHelperShortcutInstalled() }
                Button("Add…") { model.installHelperShortcut() }.disabled(model.isInstallingShortcut)
            }
        }
    }
}

private struct AccessibilitySetup: View {
    @State private var status = AccessibilityPermission.status

    var body: some View {
        Text("Moves windows directly, which is faster. WindRunner needs Accessibility access, which would also let it read and control other apps’ windows.")
            .font(.callout).foregroundStyle(.secondary)
        LabeledContent("Accessibility access") {
            HStack {
                switch status {
                case .all: Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                case .selectedApps: Label("Selected apps only", systemImage: "circle.lefthalf.filled").foregroundStyle(.orange)
                case .none: Label("Not allowed", systemImage: "xmark.circle").foregroundStyle(.secondary)
                }
                Button("Request…") { AccessibilityPermission.request() }
                Button("System Settings") { AccessibilityPermission.openSystemSettings() }
            }
        }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
            status = AccessibilityPermission.status
        }
    }
}

// MARK: - Commands

private struct CommandSettings: View {
    @Bindable var model: AppModel
    @State private var selection: String? = WindowCommand.defaults.first?.id

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                List(model.settings.commands, selection: $selection) { command in
                    HStack {
                        if let icon = CommandIcon.image(for: command.action) { Image(nsImage: icon).frame(width: 24) }
                        Text(command.name)
                        Spacer()
                        Text(command.hotkey?.displayString ?? "").foregroundStyle(.secondary)
                    }
                }
                Divider()
                HStack {
                    Button("Add Command", systemImage: "plus", action: addCommand)
                    Spacer()
                }
                .buttonStyle(.borderless).padding(8)
            }
            .frame(width: 270)
            Divider()
            if let index = model.settings.commands.firstIndex(where: { $0.id == selection }) {
                CommandDetail(model: model, command: $model.settings.commands[index], delete: deleteSelected).id(selection)
            } else {
                ContentUnavailableView("No Command Selected", systemImage: "command")
            }
        }
    }

    private func addCommand() {
        let command = WindowCommand.custom(id: UUID().uuidString, name: "Custom", rect: .columns(1, 3, of: 4))
        model.settings.commands.append(command)
        selection = command.id
    }

    private func deleteSelected() {
        let removed = selection
        selection = model.settings.commands.first?.id
        // Remove after the detail view has let go of its binding.
        DispatchQueue.main.async { model.settings.commands.removeAll { $0.id == removed } }
    }
}

private struct CommandDetail: View {
    let model: AppModel
    @Binding var command: WindowCommand
    let delete: () -> Void

    var body: some View {
        Form {
            if command.isCustom { TextField("Name", text: $command.name) }
            if case .tile(let unit) = command.action {
                Section(command.isCustom ? "Size and position: drag to choose" : "Size and position") {
                    LayoutGrid(unit: unit, isEditable: command.isCustom) { command.action = .tile($0) }
                }
            }
            Section("Keyboard shortcut") {
                HotkeyRecorder(model: model, command: $command)
                if model.failedHotkeys.contains(command.id) {
                    Label("macOS or another app already uses this shortcut.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
            }
            Section { Toggle("Show in menu", isOn: $command.showInMenu) }
            if command.isCustom { Section { Button("Delete Command", role: .destructive, action: delete) } }
        }
        .formStyle(.grouped)
    }
}

/// A 24 × 12 grid showing the area a command fills; drag to change it.
private struct LayoutGrid: View {
    let unit: UnitRect
    let isEditable: Bool
    let onChange: (UnitRect) -> Void
    private let columns = 24, rows = 12

    var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in
                let cell = CGSize(width: size.width / Double(columns), height: size.height / Double(rows))
                for column in 0..<columns {
                    for row in 0..<rows {
                        let x = (Double(column) + 0.5) / Double(columns), y = (Double(row) + 0.5) / Double(rows)
                        let filled = x > unit.x && x < unit.maxX && y > unit.y && y < unit.maxY
                        let rect = CGRect(x: Double(column) * cell.width, y: Double(row) * cell.height,
                                          width: cell.width, height: cell.height).insetBy(dx: 1, dy: 1)
                        context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(filled ? .accentColor : .gray.opacity(0.3)))
                    }
                }
            }
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                guard isEditable else { return }
                func index(_ value: CGFloat, _ length: CGFloat, _ count: Int) -> Int {
                    min(max(Int(value / length * CGFloat(count)), 0), count - 1)
                }
                let a = (index(drag.startLocation.x, proxy.size.width, columns), index(drag.startLocation.y, proxy.size.height, rows))
                let b = (index(drag.location.x, proxy.size.width, columns), index(drag.location.y, proxy.size.height, rows))
                onChange(UnitRect(x: Double(min(a.0, b.0)) / Double(columns), y: Double(min(a.1, b.1)) / Double(rows),
                                  width: Double(abs(a.0 - b.0) + 1) / Double(columns),
                                  height: Double(abs(a.1 - b.1) + 1) / Double(rows)))
            })
        }
        .aspectRatio(2, contentMode: .fit)
        .accessibilityLabel("Window area")
    }
}

private struct HotkeyRecorder: View {
    let model: AppModel
    @Binding var command: WindowCommand
    @State private var monitor: Any?
    @State private var message: String?

    var body: some View {
        HStack {
            Button(monitor == nil ? (command.hotkey?.displayString ?? "Record Shortcut") : "Type a shortcut, or ⎋ to cancel") {
                monitor == nil ? startRecording() : stopRecording()
            }
            if command.hotkey != nil && monitor == nil { Button("Clear") { command.hotkey = nil } }
        }
        .onDisappear(perform: stopRecording)
        if let message { Text(message).font(.callout).foregroundStyle(.orange) }
    }

    /// A local monitor only sees keys typed into WindRunner's own window.
    private func startRecording() {
        message = nil
        model.isRecordingHotkey = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let code = UInt32(event.keyCode), flags = event.modifierFlags
            MainActor.assumeIsolated { record(code, flags) }
            return nil
        }
    }

    private func stopRecording() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        model.isRecordingHotkey = false
    }

    private func record(_ keyCode: UInt32, _ flags: NSEvent.ModifierFlags) {
        var modifiers: HotkeyModifiers = []
        if flags.contains(.control) { modifiers.insert(.control) }
        if flags.contains(.option) { modifiers.insert(.option) }
        if flags.contains(.shift) { modifiers.insert(.shift) }
        if flags.contains(.command) { modifiers.insert(.command) }
        if keyCode == Hotkey.Key.escape && modifiers.isEmpty { return stopRecording() }

        let hotkey = Hotkey(keyCode: keyCode, modifiers: modifiers)
        if !hotkey.isValid {
            message = "Include ⌃, ⌥ or ⌘."
        } else if let other = model.settings.conflict(for: hotkey, excluding: command.id) {
            message = "\(hotkey.displayString) is already used by “\(other.name)”."
        } else {
            message = nil
            command.hotkey = hotkey
            stopRecording()
        }
    }
}

// MARK: - Ignored apps

private struct IgnoredAppSettings: View {
    @Bindable var model: AppModel
    @State private var selection: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("WindRunner leaves these apps alone. While one is in front, it receives your shortcuts instead.")
                .foregroundStyle(.secondary)
            List(model.settings.ignoredApps, id: \.self, selection: $selection) { id in
                let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
                HStack {
                    if let url { Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 20, height: 20) }
                    Text(url.map { FileManager.default.displayName(atPath: $0.path) } ?? id)
                }
            }
            HStack {
                Button("Add App…", action: addApp)
                Button("Remove") { selection.map { id in model.settings.ignoredApps.removeAll { $0 == id } } }
                    .disabled(selection == nil)
            }
        }
        .padding(20)
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK, let url = panel.url, let id = Bundle(url: url)?.bundleIdentifier,
              !model.isIgnored(id) else { return }
        model.settings.ignoredApps.append(id)
    }
}
