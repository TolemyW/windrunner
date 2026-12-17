import SwiftUI

/// Related settings in one rounded box, as in System Settings.
struct SettingsGroup<Content: View>: View {
    let title: String?
    let content: Content

    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title { Text(title).font(Theme.label).padding(.leading, 2).accessibilityAddTraits(.isHeader) }
            VStack(spacing: 0) { content }.fieldBackground()
        }
    }
}

/// A title and an explanation on the left, a control on the right.
struct SettingsRow<Control: View>: View {
    let title: String
    let note: String?
    let control: Control

    init(_ title: String, note: String? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.note = note
        self.control = control()
    }

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.body)
                if let note { Text(note).noteStyle() }
            }
            Spacer(minLength: 12)
            control
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .frame(minHeight: 40)
    }
}

/// A setting that is on or off.
struct SwitchRow: View {
    let title: String
    @Binding var isOn: Bool
    let note: String?

    init(_ title: String, isOn: Binding<Bool>, note: String? = nil) {
        self.title = title
        _isOn = isOn
        self.note = note
    }

    var body: some View {
        SettingsRow(title, note: note) {
            Toggle(title, isOn: $isOn).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
    }
}

struct RowDivider: View {
    var body: some View { Divider().padding(.horizontal, 14) }
}
