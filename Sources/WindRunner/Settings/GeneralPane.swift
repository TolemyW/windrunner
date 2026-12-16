import SwiftUI
import WindRunnerCore

struct GeneralPane: View {
    @Bindable var model: AppModel
    @State private var confirmsReset = false

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    ModeCard(title: "Shortcuts", symbol: "square.2.layers.3d", summary: "No Accessibility access needed.",
                             detail: "About half a second per move", isSelected: model.settings.mode == .shortcuts) {
                        model.settings.mode = .shortcuts
                    }
                    ModeCard(title: "Accessibility", symbol: "bolt", summary: "Moves windows directly.",
                             detail: "Faster, but needs broad access", isSelected: model.settings.mode == .accessibility) {
                        model.settings.mode = .accessibility
                    }
                }
                switch model.settings.mode {
                case .shortcuts: ShortcutsSetup(model: model)
                case .accessibility: AccessibilitySetup()
                }
                if let error = model.lastError {
                    Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
            } header: {
                Text("How WindRunner moves windows")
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
                LabeledContent("Margin around windows") {
                    HStack {
                        Slider(value: $model.settings.margin, in: Settings.marginRange, step: 2) { EmptyView() }.frame(width: 180)
                        Text("\(Int(model.settings.margin)) pt").monospacedDigit().frame(width: 44, alignment: .trailing)
                    }
                }
                Toggle("No margin along display edges", isOn: $model.settings.tightEdges)
                    .disabled(model.settings.margin == 0)
            }
            Section {
                HStack {
                    Text("WindRunner \(AppInfo.version)").foregroundStyle(.secondary)
                    Spacer()
                    Button("Restore Defaults…") { confirmsReset = true }
                }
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

private struct ModeCard: View {
    let title: String
    let symbol: String
    let summary: String
    let detail: String
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: symbol).font(.title2).foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    Spacer()
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                }
                .frame(height: 24)
                Text(title).font(.headline)
                Text(summary).font(.callout)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.04), in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(isSelected ? Color.accentColor : .primary.opacity(0.1)))
            .contentShape(.rect(cornerRadius: 10))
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
                StatusRow(text: "Ready to use", symbol: "checkmark.circle.fill", color: .green) {
                    Button("Check Again") { model.checkHelperShortcut() }
                }
            } else {
                SetupStep(number: 1, title: "Add the helper shortcut",
                          detail: "Opens the Shortcuts app. Click Add Shortcut there and keep the name “\(model.settings.shortcutName)”.") {
                    if model.isInstallingShortcut {
                        ProgressView().controlSize(.small)
                    } else {
                        Button("Add…") { model.installHelperShortcut() }.buttonStyle(.borderedProminent)
                    }
                }
                SetupStep(number: 2, title: "Allow WindRunner to run it",
                          detail: model.helperState == .missing
                              ? "The shortcut was not found. Finish step 1, then check again."
                              : "macOS asks once about Shortcuts Events. Click Allow.") {
                    Button("Check") { model.checkHelperShortcut() }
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
        Group {
            switch status {
            case .all:
                StatusRow(text: "Ready to use", symbol: "checkmark.circle.fill", color: .green) { EmptyView() }
            case .selectedApps:
                StatusRow(text: "Allowed for selected apps", symbol: "circle.lefthalf.filled", color: .orange) {
                    Button("Allow All…") { AccessibilityPermission.request() }
                    Button("System Settings") { AccessibilityPermission.openSystemSettings() }
                }
            case .none:
                SetupStep(number: 1, title: "Allow Accessibility access",
                          detail: "This also lets WindRunner read and control other apps’ windows. If macOS shows no prompt, use System Settings.") {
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

private struct StatusRow<Actions: View>: View {
    let text: String
    let symbol: String
    let color: Color
    @ViewBuilder let actions: Actions

    var body: some View {
        HStack {
            Label { Text(text) } icon: { Image(systemName: symbol).foregroundStyle(color) }
            Spacer()
            actions
        }
    }
}

private struct SetupStep<Actions: View>: View {
    let number: Int
    let title: String
    let detail: String
    @ViewBuilder let actions: Actions

    var body: some View {
        HStack(spacing: 12) {
            Text("\(number)").font(.callout.bold()).frame(width: 24, height: 24)
                .background(Color.accentColor.opacity(0.18), in: .circle).foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            actions
        }
    }
}
