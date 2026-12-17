import SwiftUI
import WindRunnerCore

/// Shows a shortcut as key caps. Click to record a new one.
struct HotkeyField: View {
    let model: AppModel
    @Binding var command: WindowCommand
    @State private var monitor: Any?
    @State private var held: HotkeyModifiers = []
    @State private var message: String?
    @State private var conflict: (hotkey: Hotkey, other: WindowCommand)?

    private var isRecording: Bool { monitor != nil }
    private var defaultHotkey: Hotkey? { WindowCommand.defaults.first { $0.id == command.id }?.hotkey }

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            HStack(spacing: 6) {
                if !isRecording, let defaultHotkey, command.hotkey != defaultHotkey,
                   model.settings.conflict(for: defaultHotkey, excluding: command.id) == nil {
                    Button("Use Default", systemImage: "arrow.counterclockwise") { command.hotkey = defaultHotkey }
                        .labelStyle(.iconOnly).buttonStyle(.borderless).help("Use the default, \(defaultHotkey.displayString)")
                }
                HStack(spacing: 8) {
                    Button { isRecording ? stopRecording() : startRecording() } label: { label }
                        .buttonStyle(.plain)
                        .accessibilityLabel(command.hotkey.map { "Shortcut \($0.displayString)" } ?? "Record Shortcut")
                    if !isRecording, command.hotkey != nil {
                        Button("Remove", systemImage: "xmark") { command.hotkey = nil }
                            .labelStyle(.iconOnly).buttonStyle(.plain).font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary).help("Remove this shortcut")
                    }
                }
                .padding(.horizontal, 10)
                .fieldBackground(isActive: isRecording)
            }
            if let message { Text(message).font(Theme.note).foregroundStyle(.orange) }
            if let conflict {
                HStack {
                    Text("Used by “\(conflict.other.name)”").font(Theme.note).foregroundStyle(.orange)
                    Button("Use Here Instead") { takeOver() }.controlSize(.small)
                }
            }
        }
        .onDisappear(perform: stopRecording)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stopRecording() }
    }

    private var label: some View {
        HStack(spacing: 3) {
            if isRecording {
                if held.isEmpty {
                    Text("Type a shortcut").foregroundStyle(.secondary)
                } else {
                    ForEach(Array(held.symbols), id: \.self) { KeyCap(text: String($0)) }
                }
            } else if let hotkey = command.hotkey {
                ForEach(Array(hotkey.modifiers.symbols), id: \.self) { KeyCap(text: String($0)) }
                KeyCap(text: hotkey.keyName)
            } else {
                Text("Record Shortcut")
            }
        }
        .font(Theme.body)
        .frame(minHeight: 34)
        .contentShape(.rect)
        .help(isRecording ? "Press ⎋ to cancel" : "Click to record a new shortcut")
    }

    /// A local monitor only sees keys typed into WindRunner's own window.
    private func startRecording() {
        message = nil
        conflict = nil
        held = []
        model.isRecordingHotkey = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            let code = UInt32(event.keyCode), modifiers = HotkeyModifiers(event.modifierFlags), isKey = event.type == .keyDown
            MainActor.assumeIsolated { isKey ? record(Hotkey(keyCode: code, modifiers: modifiers)) : (held = modifiers) }
            return nil
        }
    }

    private func stopRecording() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        model.isRecordingHotkey = false
    }

    private func record(_ hotkey: Hotkey) {
        if hotkey.keyCode == Hotkey.Key.escape && hotkey.modifiers.isEmpty { return stopRecording() }
        guard hotkey.isValid else {
            message = "Include ⌃, ⌥ or ⌘."
            return
        }
        message = nil
        if let other = model.settings.conflict(for: hotkey, excluding: command.id) {
            conflict = (hotkey, other)
        } else {
            command.hotkey = hotkey
        }
        stopRecording()
    }

    private func takeOver() {
        guard let conflict else { return }
        if let index = model.settings.commands.firstIndex(where: { $0.id == conflict.other.id }) {
            model.settings.commands[index].hotkey = nil
        }
        command.hotkey = conflict.hotkey
        self.conflict = nil
    }
}

private struct KeyCap: View {
    let text: String

    var body: some View {
        Text(text).font(.system(size: 13, weight: .medium, design: .rounded))
            .padding(.horizontal, 6).frame(minWidth: 24, minHeight: 22)
            .background(Color(nsColor: .controlColor), in: .rect(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.primary.opacity(0.15)))
            .shadow(color: .black.opacity(0.15), radius: 0.5, y: 1)
    }
}

extension HotkeyModifiers {
    init(_ flags: NSEvent.ModifierFlags) {
        self = []
        if flags.contains(.control) { insert(.control) }
        if flags.contains(.option) { insert(.option) }
        if flags.contains(.shift) { insert(.shift) }
        if flags.contains(.command) { insert(.command) }
    }
}
