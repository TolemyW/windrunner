import SwiftUI
import WindRunnerCore

/// Laid out like a classic Mac settings pane: what it is about on the left, the choices on the right.
struct GeneralPane: View {
    @Bindable var model: AppModel
    @State private var confirmsReset = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.sectionSpacing) {
                SettingsRow("Move windows with") {
                    ModeOption(title: "Shortcuts", note: "Needs no Accessibility access. A move takes about half a second.",
                               isSelected: model.settings.mode == .shortcuts) { model.settings.mode = .shortcuts }
                    if model.settings.mode == .shortcuts { ShortcutsSetup(model: model).padding(.leading, 22) }
                    ModeOption(title: "Accessibility", note: "Faster, but macOS also lets WindRunner read and control other apps.",
                               isSelected: model.settings.mode == .accessibility) { model.settings.mode = .accessibility }
                    if model.settings.mode == .accessibility { AccessibilitySetup().padding(.leading, 22) }
                    if let error = model.lastError {
                        Label(error, systemImage: "exclamationmark.triangle.fill").font(Theme.note).foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Divider()
                SettingsRow("Displays") {
                    Option("Continue on the next display", isOn: $model.settings.repeatAcrossDisplays,
                           note: "Press Left or Right again when the window already fills that half.")
                    Option("Snap windows dragged to an edge", isOn: $model.settings.snapByDragging,
                           note: "Turn off tiling by dragging in System Settings › Desktop & Dock first.")
                }
                SettingsRow("Space between windows") {
                    HStack(spacing: 12) {
                        Slider(value: $model.settings.margin, in: Settings.marginRange, step: 2) { EmptyView() }.frame(width: 220)
                        Text("\(Int(model.settings.margin)) pt").font(Theme.body).monospacedDigit()
                    }
                    Option("Keep windows flush with the display edges", isOn: $model.settings.tightEdges)
                        .disabled(model.settings.margin == 0)
                }
                SettingsRow("WindRunner") {
                    Option("Open at login", isOn: Binding(get: { model.opensAtLogin }, set: { model.setOpensAtLogin($0) }))
                    Option("Hide the menu bar icon", isOn: $model.settings.hideMenuBarIcon,
                           note: "Open WindRunner again from Finder or Spotlight to get back here.")
                }
                Divider()
                HStack {
                    Text("Version \(AppInfo.version)").font(Theme.note).foregroundStyle(.secondary)
                    Spacer()
                    Button("Restore Defaults…") { confirmsReset = true }
                }
            }
            .padding(Theme.margin)
        }
        .confirmationDialog("Restore all settings to their defaults?", isPresented: $confirmsReset) {
            Button("Restore Defaults", role: .destructive) { model.restoreDefaults() }
        } message: {
            Text("This removes your own commands, shortcuts and ignored apps. WindRunner keeps moving windows the same way.")
        }
    }
}

private struct SettingsRow<Content: View>: View {
    let title: String
    let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 24) {
            Text(title).font(Theme.label).frame(width: 170, alignment: .trailing)
            VStack(alignment: .leading, spacing: Theme.rowSpacing) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct Option: View {
    let title: String
    @Binding var isOn: Bool
    let note: String?

    init(_ title: String, isOn: Binding<Bool>, note: String? = nil) {
        self.title = title
        _isOn = isOn
        self.note = note
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Theme.body)
                if let note { Text(note).noteStyle() }
            }
        }
        .toggleStyle(.checkbox)
    }
}

private struct ModeOption: View {
    let title: String
    let note: String
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(Theme.body)
                    Text(note).noteStyle()
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct ShortcutsSetup: View {
    let model: AppModel

    var body: some View {
        Group {
            if model.helperState == .ready {
                SetupPanel {
                    HStack {
                        Label { Text("Ready to use") } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                        Spacer()
                        Button("Check Again") { model.checkHelperShortcut() }
                    }
                }
            } else {
                SetupPanel {
                    SetupStep(number: 1, title: "Add the helper shortcut",
                              detail: "In the Shortcuts app, click Add Shortcut. Keep the name “\(model.settings.shortcutName)”.") {
                        if model.isInstallingShortcut {
                            ProgressView().controlSize(.small)
                        } else {
                            Button("Add…") { model.installHelperShortcut() }.buttonStyle(.borderedProminent)
                        }
                    }
                    Divider()
                    SetupStep(number: 2, title: "Let WindRunner run it",
                              detail: model.helperState == .missing
                                  ? "The shortcut is not there yet. Finish step 1, then check again."
                                  : "When macOS asks about Shortcuts Events, click Allow.") {
                        Button("Check") { model.checkHelperShortcut() }
                    }
                }
            }
        }
        // Coming back from the Shortcuts app is the moment to see whether step 1 is done.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if model.isWaitingForHelper { model.checkHelperShortcut() }
        }
    }
}

private struct AccessibilitySetup: View {
    @State private var status = AccessibilityPermission.status

    var body: some View {
        SetupPanel {
            HStack(spacing: 8) {
                switch status {
                case .all:
                    Label { Text("Ready to use") } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                    Spacer()
                case .selectedApps:
                    Label { Text("Allowed for selected apps") } icon: { Image(systemName: "circle.lefthalf.filled").foregroundStyle(.orange) }
                    Spacer()
                    Button("System Settings") { AccessibilityPermission.openSystemSettings() }
                    Button("Allow All…") { AccessibilityPermission.request() }
                case .none:
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Allow Accessibility access")
                        Text("If macOS does not ask, allow WindRunner in System Settings.").noteStyle()
                    }
                    Spacer()
                    Button("System Settings") { AccessibilityPermission.openSystemSettings() }
                    Button("Request…") { AccessibilityPermission.request() }.buttonStyle(.borderedProminent)
                }
            }
        }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
            status = AccessibilityPermission.status
        }
    }
}

/// The only boxed area in the window: what is left to do before WindRunner works.
private struct SetupPanel<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .font(Theme.body)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.primary.opacity(0.05), in: .rect(cornerRadius: 8))
    }
}

private struct SetupStep<Actions: View>: View {
    let number: Int
    let title: String
    let detail: String
    @ViewBuilder let actions: Actions

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number)").font(Theme.label).monospacedDigit().foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                Text(detail).noteStyle()
            }
            Spacer(minLength: 12)
            actions
        }
    }
}
