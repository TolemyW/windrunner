import SwiftUI
import WindRunnerCore

struct CommandsPane: View {
    @Bindable var model: AppModel
    @State private var selection: String? = WindowCommand.defaults.first?.id
    /// The command just added, whose name is ready to be typed.
    @State private var newCommand: String?

    private static let groupTitles = [
        0: "Halves", 1: "Quarters", 2: "Thirds", 3: "Two thirds", 4: "Displays", 5: "Size and position",
    ]

    /// No vertical insets, so that all built-in commands fit without scrolling.
    private static let rowInsets = EdgeInsets(top: 0, leading: 6, bottom: 0, trailing: 6)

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
                            .frame(maxWidth: .infinity, minHeight: group.title == groups.first?.title ? 18 : 27, alignment: .bottomLeading)
                            .padding(.bottom, 3).listRowInsets(Self.rowInsets)
                            .listRowSeparator(.hidden).selectionDisabled().accessibilityAddTraits(.isHeader)
                        ForEach(group.commands) { command in
                            CommandRow(command: command, hasProblem: model.failedHotkeys.contains(command.id))
                                .listRowInsets(Self.rowInsets).listRowSeparator(.hidden)
                                .contextMenu { if command.isCustom { Button("Delete") { delete(command.id) } } }
                        }
                    }
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
                .scrollIndicators(.never)
                .environment(\.defaultMinListRowHeight, 18)
                .onChange(of: selection) { _, id in 
                    guard let id else { return }
                    if id != newCommand { newCommand = nil }
                    // Once the list has the row of a command that was just added.
                    DispatchQueue.main.async { scroll.scrollTo(id) }
                }
            }
            Divider()
            Button("New Command", systemImage: "plus", action: addCommand)
                .buttonStyle(.borderless).font(Theme.body)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 22).padding(.vertical, 10)
        }
    }

    private func detail(_ command: Binding<WindowCommand>) -> some View {
        VStack(spacing: 0) {
            // Outside the part that is rebuilt per command, so the window glides from one layout to the next.
            DisplayStage(action: command.wrappedValue.action) { command.wrappedValue.action = .tile($0) }
                .frame(height: 400)
            Divider()
            CommandDetail(model: model, command: command, isNew: newCommand == command.wrappedValue.id) { selection.map(delete) }
                .id(selection)
        }
    }

    private func addCommand() {
        let command = WindowCommand.custom(id: UUID().uuidString, name: "New Command", rect: .columns(1, 3, of: 4))
        model.settings.commands.append(command)
        newCommand = command.id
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
        .frame(height: 23)
    }
}

private struct CommandDetail: View {
    let model: AppModel
    @Binding var command: WindowCommand
    let isNew: Bool
    let delete: () -> Void
    @FocusState private var isNaming: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.rowSpacing) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    if command.isCustom {
                        TextField("Name", text: $command.name).textFieldStyle(.plain).font(Theme.title)
                            .focused($isNaming).onSubmit { isNaming = false }
                            .padding(.horizontal, 10).frame(height: 34)
                            .fieldBackground(isActive: isNaming)
                            .onAppear { if isNew { isNaming = true } }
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
                LayoutFields(unit: unit) { command.action = .tile($0) }.padding(.top, 4)
            }
            HStack {
                Toggle("Show in menu", isOn: $command.showInMenu).font(Theme.body)
                Spacer()
                if let standard = command.changedFrom {
                    Button("Reset Size") { command.action = standard }.help("Use the original size and position")
                }
                if command.isCustom { Button("Delete Command", role: .destructive, action: delete) }
            }
            .padding(.top, 4)
        }
        .padding(Theme.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var explanation: String {
        switch command.action {
        case .tile:
            if command.isCustom && command.hotkey == nil {
                return "Name it, drag the window above to set its area, then record a shortcut. Changes are saved as you make them."
            }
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
