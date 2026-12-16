import SwiftUI
import UniformTypeIdentifiers
import WindRunnerCore

struct IgnoredAppsPane: View {
    @Bindable var model: AppModel
    @State private var isDropTarget = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.rowSpacing) {
            Text("Apps to leave alone").font(Theme.title)
            Text("WindRunner does not move windows of these apps. They receive your shortcuts instead.").noteStyle()
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(model.settings.ignoredApps, id: \.self) { id in
                        IgnoredAppRow(id: id) { model.settings.ignoredApps.removeAll { $0 == id } }
                        Divider()
                    }
                }
            }
            .overlay {
                if model.settings.ignoredApps.isEmpty {
                    Text("Drop an app here, or choose Ignore from the WindRunner menu while the app is in front.")
                        .noteStyle().multilineTextAlignment(.center).frame(maxWidth: 300)
                }
            }
            .background(.primary.opacity(isDropTarget ? 0.1 : 0.04), in: .rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(isDropTarget ? Color.accentColor : .clear, lineWidth: 2))
            .dropDestination(for: URL.self) { urls, _ in
                urls.forEach(add)
                return true
            } isTargeted: { isDropTarget = $0 }
            Button("Add App…", action: chooseApps)
        }
        .padding(Theme.margin)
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
            VStack(alignment: .leading, spacing: 2) {
                Text(url.map { $0.deletingPathExtension().lastPathComponent } ?? id).font(Theme.body)
                if url == nil { Text("Not installed").noteStyle() }
            }
            Spacer()
            Button("Remove", action: remove).controlSize(.small)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
    }
}
