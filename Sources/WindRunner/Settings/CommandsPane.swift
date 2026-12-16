import SwiftUI
import WindRunnerCore

struct CommandsPane: View {
    @Bindable var model: AppModel
    @State private var selection: String? = WindowCommand.defaults.first?.id

    private static let groupTitles = [
        0: "Halves", 1: "Quarters", 2: "Thirds", 3: "Two Thirds", 4: "Displays", 5: "Size and Position",
    ]

    private var groups: [(title: String, commands: [WindowCommand])] {
        Dictionary(grouping: model.settings.commands, by: \.group).sorted { $0.key < $1.key }
            .map { (Self.groupTitles[$0.key] ?? "Custom", $0.value) }
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                ScrollViewReader { scroll in
                    List(selection: $selection) {
                        ForEach(groups, id: \.title) { group in
                            Section(group.title) {
                                ForEach(group.commands) { command in
                                    CommandRow(command: command, hasProblem: model.failedHotkeys.contains(command.id))
                                        .listRowSeparator(.hidden)
                                        .contextMenu { if command.isCustom { Button("Delete") { delete(command.id) } } }
                                }
                            }
                        }
                    }
                    .listStyle(.inset)
                    .scrollContentBackground(.hidden)
                    .environment(\.defaultMinListRowHeight, 26)
                    .onChange(of: selection) { _, id in if let id { scroll.scrollTo(id) } }
                }
                Divider()
                HStack {
                    Button("New Command", systemImage: "plus", action: addCommand)
                    Spacer()
                }
                .buttonStyle(.borderless).padding(10)
            }
            .frame(width: 270)
            .background(.primary.opacity(0.03))
            Divider()
            if let index = model.settings.commands.firstIndex(where: { $0.id == selection }) {
                CommandDetail(model: model, command: $model.settings.commands[index]) { selection.map(delete) }.id(selection)
            } else {
                ContentUnavailableView("No Command Selected", systemImage: "command")
            }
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
    /// Increased while the row has the accent-colored selection behind it.
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        HStack(spacing: 8) {
            if let icon = CommandIcon.image(for: command.action) {
                Image(nsImage: icon).foregroundStyle(prominence == .increased ? Color.white : .accentColor).frame(width: 24)
            }
            Text(command.name).lineLimit(1)
            Spacer(minLength: 4)
            if hasProblem { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            if let hotkey = command.hotkey {
                Text(hotkey.displayString).font(.callout).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 1)
    }
}

private struct CommandDetail: View {
    let model: AppModel
    @Binding var command: WindowCommand
    let delete: () -> Void

    var body: some View {
        Form {
            Section {
                DisplayPreview(action: command.action, isEditable: command.isCustom) { command.action = .tile($0) }
                    .padding(.vertical, 4)
            } header: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(command.name.isEmpty ? "Untitled" : command.name).font(.title2.bold())
                    Text(explanation).font(.callout).foregroundStyle(.secondary)
                }
                .padding(.bottom, 4)
            }
            if command.isCustom { Section { TextField("Name", text: $command.name) } }
            Section {
                HStack {
                    Text("Keyboard shortcut")
                    Spacer()
                    HotkeyField(model: model, command: $command)
                }
                Toggle("Show in menu", isOn: $command.showInMenu)
            } footer: {
                if model.failedHotkeys.contains(command.id) {
                    Label("macOS or another app already uses this shortcut. Choose a different one.",
                          systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
            }
            if command.isCustom { Section { Button("Delete Command", role: .destructive, action: delete) } }
        }
        .formStyle(.grouped)
    }

    private var explanation: String {
        switch command.action {
        case .tile(let unit):
            let size = "\(Int((unit.width * 100).rounded()))% wide, \(Int((unit.height * 100).rounded()))% high."
            if command.isCustom { return size + " Drag on the display to change it." }
            let continues = model.settings.repeatAcrossDisplays && (unit == .leftHalf || unit == .rightHalf)
            return continues ? size + " Repeat to continue on the next display." : size
        case .moveToDisplay: return "Moves the window and keeps its layout."
        case .center: return "Centers the window without resizing it."
        case .restore: return "Returns the window to where it was before."
        }
    }
}
