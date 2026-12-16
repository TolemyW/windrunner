import SwiftUI
import UniformTypeIdentifiers
import WindRunnerCore

struct IgnoredAppsPane: View {
    @Bindable var model: AppModel

    var body: some View {
        Form {
            Section {
                if model.settings.ignoredApps.isEmpty {
                    ContentUnavailableView {
                        Label("No Ignored Apps", systemImage: "nosign")
                    } description: {
                        Text("Add an app here, drop it on this window, or choose Ignore from the menu while it is in front.")
                    }
                    .padding(.vertical, 40)
                }
                ForEach(model.settings.ignoredApps, id: \.self) { id in
                    IgnoredAppRow(id: id) { model.settings.ignoredApps.removeAll { $0 == id } }
                }
            } header: {
                Text("WindRunner leaves these apps alone, and they receive your shortcuts instead.")
                    .font(.callout).foregroundStyle(.secondary)
            } footer: {
                Button("Add App…", action: chooseApps)
            }
        }
        .formStyle(.grouped)
        .dropDestination(for: URL.self) { urls, _ in
            urls.forEach(add)
            return true
        }
    }

    private func chooseApps() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        if panel.runModal() == .OK { panel.urls.forEach(add) }
    }

    private func add(_ url: URL) {
        guard let id = Bundle(url: url)?.bundleIdentifier, !model.isIgnored(id) else { return }
        model.settings.ignoredApps.append(id)
    }
}

private struct IgnoredAppRow: View {
    let id: String
    let remove: () -> Void

    var body: some View {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
        HStack(spacing: 10) {
            if let url {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 28, height: 28)
            } else {
                Image(systemName: "app.dashed").font(.title2).frame(width: 28, height: 28)
            }
            VStack(alignment: .leading) {
                Text(url.map { $0.deletingPathExtension().lastPathComponent } ?? id)
                if url == nil { Text("Not installed").font(.callout).foregroundStyle(.secondary) }
            }
            Spacer()
            Button("Remove", systemImage: "minus.circle", action: remove).labelStyle(.iconOnly).buttonStyle(.borderless)
        }
    }
}
