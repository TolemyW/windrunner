import SwiftUI
import WindRunnerCore

struct CommandsPane: View {
    @Bindable var model: AppModel
    @State private var selection: String? = WindowCommand.defaults.first?.id

    private static let groupTitles = [
        0: "Halves", 1: "Quarters", 2: "Thirds", 3: "Two thirds", 4: "Displays", 5: "Size and position",
    ]

    private var groups: [(title: String, commands: [WindowCommand])] {
        Dictionary(grouping: model.settings.commands, by: \.group).sorted { $0.key < $1.key }
            .map { (Self.groupTitles[$0.key] ?? "Your commands", $0.value) }
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 248)
            Divider()
            if let index = model.settings.commands.firstIndex(where: { $0.id == selection }) {
                detail($model.settings.commands[index])
            } else {
                ContentUnavailableView("Select a command", systemImage: "rectangle.split.2x1")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            ScrollViewReader { scroll in
                List(selection: $selection) {
                    ForEach(groups, id: \.title) { group in
                        // A plain row rather than a section header, which would stick and cover the rows below it.
                        Text(group.title).font(Theme.group).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 30, alignment: .bottomLeading)
                            .listRowSeparator(.hidden).selectionDisabled().accessibilityAddTraits(.isHeader)
                        ForEach(group.commands) { command in
                            CommandRow(command: command, hasProblem: model.failedHotkeys.contains(command.id))
                                .listRowSeparator(.hidden)
                                .contextMenu { if command.isCustom { Button("Delete") { delete(command.id) } } }
                        }
                    }
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, 26)
                .onChange(of: selection) { _, id in if let id { scroll.scrollTo(id) } }
            }
            Divider()
            Button("New Command", systemImage: "plus", action: addCommand)
                .buttonStyle(.borderless).font(Theme.body)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.vertical, 10)
        }
    }

    private func detail(_ command: Binding<WindowCommand>) -> some View {
        VStack(spacing: 0) {
            // Outside the part that is rebuilt per command, so the window glides from one layout to the next.
            DisplayStage(action: command.wrappedValue.action) { command.wrappedValue.action = .tile($0) }
                .frame(height: 390)
            Divider()
            CommandDetail(model: model, command: command) { selection.map(delete) }.id(selection)
        }
    }

    private func addCommand() {
        let command = WindowCommand.custom(id: UUID().uuidString, name: "New Command", rect: .columns(1, 3, of: 4))
        model.settings.commands.append(command)
        selection = command.id
    }

    private func delete(_ id: String) {
        if selection == id { selection = model.settings.commands.first?.id }
        // Remove after the detail view has let go of its binding.
        DispatchQueue.main.async { model.settings.commands.removeAll { $0.id == id } }
    }
}

private struct CommandRow: View {
    let command: WindowCommand
    let hasProblem: Bool

    var body: some View {
        HStack(spacing: 10) {
            if let icon = CommandIcon.image(for: command.action) { Image(nsImage: icon).frame(width: 22) }
            Text(command.name).font(Theme.body).lineLimit(1)
            Spacer(minLength: 4)
            if hasProblem {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).help("This shortcut is not available")
            }
            if let hotkey = command.hotkey {
                Text(hotkey.displayString).font(Theme.note).foregroundStyle(.secondary)
            }
        }
    }
}

private struct CommandDetail: View {
    let model: AppModel
    @Binding var command: WindowCommand
    let delete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.rowSpacing) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    if command.isCustom {
                        TextField("Name", text: $command.name).textFieldStyle(.plain).font(Theme.title)
                    } else {
                        Text(command.name).font(Theme.title)
                    }
                    Text(explanation).noteStyle()
                }
                Spacer(minLength: 0)
                HotkeyField(model: model, command: $command)
            }
            if model.failedHotkeys.contains(command.id) {
                Label("macOS or another app already uses this shortcut. Choose a different one.", systemImage: "exclamationmark.triangle.fill")
                    .font(Theme.note).foregroundStyle(.orange)
            }
            if case .tile(let unit) = command.action {
                HStack(spacing: 14) {
                    PercentField("Width", value: unit.width) { edit(unit, $0) { $0.setWidth($1) } }
                    PercentField("Height", value: unit.height) { edit(unit, $0) { $0.setHeight($1) } }
                    PercentField("Left", value: unit.x) { edit(unit, $0) { $0.setX($1) } }
                    PercentField("Top", value: unit.y) { edit(unit, $0) { $0.setY($1) } }
                    Spacer(minLength: 0)
                    if let standard = command.changedFrom { Button("Reset") { command.action = standard }.help("Use the original size and position") }
                }
                .padding(.top, 4)
            }
            HStack {
                Toggle("Show in menu", isOn: $command.showInMenu).font(Theme.body)
                Spacer()
                if command.isCustom { Button("Delete Command", role: .destructive, action: delete) }
            }
            .padding(.top, 8)
        }
        .padding(Theme.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func edit(_ unit: UnitRect, _ value: Double, _ change: (inout UnitRect, Double) -> Void) {
        var unit = unit
        change(&unit, value)
        command.action = .tile(unit)
    }

    private var explanation: String {
        switch command.action {
        case .tile:
            let hint = "Drag the window or its edges to change it."
            return model.settings.repeatAcrossDisplays && command.side != nil
                ? hint + "\nRepeat to continue on the next display." : hint
        case .moveToDisplay:
            return Displays.fullFrames.count > 1 ? "Moves the window and keeps its layout." : "Connect a second display to use this command."
        case .center: return "Centers the window without resizing it."
        case .restore: return "Returns the window to its size and position before WindRunner moved it."
        }
    }
}

/// A percentage that can be typed or stepped.
private struct PercentField: View {
    let title: String
    let value: Double
    let onChange: (Double) -> Void

    init(_ title: String, value: Double, onChange: @escaping (Double) -> Void) {
        self.title = title
        self.value = value
        self.onChange = onChange
    }

    private var percent: Binding<Int> {
        Binding {
            Int((value * 100).rounded())
        } set: { new in
            // Leaving the field unchanged must not turn two thirds into 67%.
            if new != Int((value * 100).rounded()) { onChange(Double(new) / 100) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Theme.note).foregroundStyle(.secondary)
            HStack(spacing: 3) {
                TextField(title, value: percent, format: .number).labelsHidden()
                    .multilineTextAlignment(.trailing).monospacedDigit().frame(width: 42)
                Text("%").font(Theme.body).foregroundStyle(.secondary)
                Stepper(title, value: percent, in: 0...100).labelsHidden()
            }
        }
    }
}
