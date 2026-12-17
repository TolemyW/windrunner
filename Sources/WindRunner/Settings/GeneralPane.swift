import SwiftUI
import WindRunnerCore

struct GeneralPane: View {
    @Bindable var model: AppModel
    @State private var confirmsReset = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                mode
                SettingsGroup("Arranging windows") {
                    SwitchRow("Continue on the next display", isOn: $model.settings.repeatAcrossDisplays,
                              note: "Press Left or Right again to send the window across.")
                    RowDivider()
                    SwitchRow("Snap windows dragged to an edge", isOn: $model.settings.snapByDragging,
                              note: "Turn off tiling by dragging in System Settings › Desktop & Dock first.")
                    RowDivider()
                    spacing
                    RowDivider()
                    SwitchRow("Keep windows flush with the display edges", isOn: $model.settings.tightEdges)
                        .disabled(model.settings.margin == 0).opacity(model.settings.margin == 0 ? 0.45 : 1)
                }
                SettingsGroup("WindRunner") {
                    SwitchRow("Open at login", isOn: Binding(get: { model.opensAtLogin }, set: { model.setOpensAtLogin($0) }))
                    RowDivider()
                    SwitchRow("Hide the menu bar icon", isOn: $model.settings.hideMenuBarIcon,
                              note: "Open WindRunner again from Finder or Spotlight to get back here.")
                }
                HStack {
                    Text("Version \(AppInfo.version)").font(Theme.note).foregroundStyle(.secondary)
                    Spacer()
                    Button("Restore Defaults…") { confirmsReset = true }
                }
                .padding(.leading, 2)
            }
            .padding(.horizontal, Theme.margin).padding(.vertical, 20)
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
        .confirmationDialog("Restore all settings to their defaults?", isPresented: $confirmsReset) {
            Button("Restore Defaults", role: .destructive) { model.restoreDefaults() }
        } message: {
            Text("This removes your own commands, shortcuts and ignored apps. WindRunner keeps moving windows the same way.")
        }
    }

    private var mode: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Move windows with").font(Theme.label).padding(.leading, 2).accessibilityAddTraits(.isHeader)
            HStack(spacing: 12) {
                ModeCard(title: "Shortcuts", symbol: "square.2.layers.3d.fill", color: .indigo,
                         note: "Needs no Accessibility access. A move takes about half a second.",
                         isSelected: model.settings.mode == .shortcuts) { model.settings.mode = .shortcuts }
                ModeCard(title: "Accessibility", symbol: "accessibility", color: .blue,
                         note: "Faster, but macOS also lets WindRunner read and control other apps.",
                         isSelected: model.settings.mode == .accessibility) { model.settings.mode = .accessibility }
            }
            .fixedSize(horizontal: false, vertical: true)
            switch model.settings.mode {
            case .shortcuts: ShortcutsSetup(model: model)
            case .accessibility: AccessibilitySetup()
            }
            if let error = model.lastError {
                Label(error, systemImage: "exclamationmark.triangle.fill").font(Theme.note).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var spacing: some View {
        SettingsRow("Space between windows") {
            SpacingPreview(margin: model.settings.margin, tightEdges: model.settings.tightEdges)
            // Rounded here, because a slider with steps draws a tick mark for each of them.
            Slider(value: Binding(get: { model.settings.margin }, set: { model.settings.margin = ($0 / 2).rounded() * 2 }),
                   in: Settings.marginRange) { Text("Space between windows") }
                .labelsHidden().frame(width: 180)
            Text(model.settings.margin == 0 ? "None" : "\(Int(model.settings.margin)) pt")
                .font(Theme.body).monospacedDigit().foregroundStyle(.secondary).frame(width: 38, alignment: .trailing)
        }
    }
}

/// One way of moving windows, with what it costs.
private struct ModeCard: View {
    let title: String
    let symbol: String
    let color: Color
    let note: String
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: symbol).font(.system(size: 17, weight: .medium)).foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(color.gradient, in: .rect(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(Theme.label)
                    Text(note).noteStyle()
                }
                Spacer(minLength: 0)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle").font(.system(size: 16))
                    .foregroundStyle(isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.tertiary))
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .fieldBackground(isActive: isSelected)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Two windows side by side. The gap is exaggerated so that small changes can be seen.
private struct SpacingPreview: View {
    let margin: Double
    let tightEdges: Bool

    var body: some View {
        let gap = 1 + margin / Settings.marginRange.upperBound * 6
        HStack(spacing: gap) {
            ForEach(0..<2, id: \.self) { _ in
                VStack(spacing: 0) {
                    Color(white: 0.8).frame(height: 5)
                    Color(white: 0.97)
                }
                .clipShape(.rect(cornerRadius: 2))
            }
        }
        .padding(margin == 0 || tightEdges ? 0 : gap)
        .frame(width: 60, height: 36)
        .background { Wallpaper() }
        .clipShape(.rect(cornerRadius: 4))
        .padding(1.5)
        .background(Color(white: 0.25), in: .rect(cornerRadius: 5.5))
        .accessibilityHidden(true)
    }
}

// MARK: - Setup

private struct ReadyLabel: View {
    var body: some View {
        Label { Text("Ready to use") } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
    }
}

private extension View {
    func setupRow() -> some View { font(Theme.body).padding(.horizontal, 14).padding(.vertical, 9) }
}

private struct ShortcutsSetup: View {
    let model: AppModel

    var body: some View {
        Group {
            if model.helperState == .ready {
                SettingsGroup {
                    HStack {
                        ReadyLabel()
                        Spacer()
                        Button("Check Again") { model.checkHelperShortcut() }
                    }
                    .setupRow()
                }
            } else {
                SettingsGroup {
                    SetupStep(number: 1, title: "Add the helper shortcut",
                              detail: "In the Shortcuts app, click Add Shortcut. Keep the name “\(model.settings.shortcutName)”.") {
                        if model.isInstallingShortcut {
                            ProgressView().controlSize(.small)
                        } else {
                            Button("Add…") { model.installHelperShortcut() }.buttonStyle(.borderedProminent)
                        }
                    }
                    RowDivider()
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
        SettingsGroup {
            HStack(spacing: 8) {
                switch status {
                case .all:
                    ReadyLabel()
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
            .setupRow()
        }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
            status = AccessibilityPermission.status
        }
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
        .setupRow()
    }
}
