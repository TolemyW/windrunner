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
            DisplayStage(action: command.wrappedValue.action, repeats: model.settings.repeatAcrossDisplays,
                         isEditable: command.wrappedValue.isCustom) { command.wrappedValue.action = .tile($0) }
                .frame(height: 380)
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

    private var explanation: String {
        switch command.action {
        case .tile(let unit):
            let size = "\(Int((unit.width * 100).rounded()))% of the display’s width, \(Int((unit.height * 100).rounded()))% of its height."
            if command.isCustom { return size + "\nDrag on the display above to change it." }
            let continues = model.settings.repeatAcrossDisplays && (unit == .leftHalf || unit == .rightHalf)
            return continues ? size + "\nPress again to continue on the next display." : size
        case .moveToDisplay:
            return Displays.fullFrames.count > 1 ? "Moves the window and keeps its layout." : "Connect a second display to use this command."
        case .center: return "Centers the window without resizing it."
        case .restore: return "Returns the window to its size and position before WindRunner moved it."
        }
    }
}
