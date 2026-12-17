import SwiftUI
import UniformTypeIdentifiers
import WindRunnerCore

/// The apps WindRunner leaves alone, and the open ones that can be added with a click.
struct IgnoredAppsPane: View {
    @Bindable var model: AppModel
    @State private var isDropTarget = false
    @State private var openApps = AppEntry.open

    private var suggestions: [AppEntry] { openApps.filter { !model.isIgnored($0.id) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Apps to leave alone").font(Theme.title)
                        Text("WindRunner does not move windows of these apps. They receive your shortcuts instead.").noteStyle()
                    }
                    Spacer(minLength: 0)
                    Button("Add App…", action: chooseApps)
                }
                if model.settings.ignoredApps.isEmpty { emptyState } else { ignored }
                if !suggestions.isEmpty {
                    SettingsGroup("Open now") {
                        ForEach(suggestions) { app in
                            if app.id != suggestions.first?.id { AppDivider() }
                            AppRow(app: app) { Button("Ignore") { add(app.id) } }
                        }
                    }
                }
            }
            .padding(Theme.margin)
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
        .dropDestination(for: URL.self) { urls, _ in
            let ids = urls.compactMap { Bundle(url: $0)?.bundleIdentifier }
            ids.forEach(add)
            return !ids.isEmpty
        } isTargeted: { isDropTarget = $0 }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)) { _ in refresh() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)) { _ in refresh() }
    }

    private var ignored: some View {
        SettingsGroup("Ignored") {
            ForEach(model.settings.ignoredApps, id: \.self) { id in
                if id != model.settings.ignoredApps.first { AppDivider() }
                AppRow(app: AppEntry(id: id)) { Button("Remove") { remove(id) } }
            }
        }
        .overlay { if isDropTarget { dropOutline } }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "macwindow.badge.plus").font(.system(size: 26, weight: .light)).foregroundStyle(.secondary)
                .padding(.bottom, 4)
            Text("No ignored apps").font(Theme.label)
            Text("Drop an app here, or pick one that is open below.").noteStyle()
        }
        .frame(maxWidth: .infinity, minHeight: 132)
        .overlay {
            if isDropTarget {
                dropOutline
            } else {
                RoundedRectangle(cornerRadius: Theme.fieldRadius)
                    .strokeBorder(.primary.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
            }
        }
    }

    private var dropOutline: some View {
        RoundedRectangle(cornerRadius: Theme.fieldRadius).strokeBorder(Color.accentColor, lineWidth: 2)
    }

    private func refresh() { openApps = AppEntry.open }

    private func chooseApps() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        if panel.runModal() == .OK { panel.urls.compactMap { Bundle(url: $0)?.bundleIdentifier }.forEach(add) }
    }

    private func add(_ id: String) {
        guard !model.isIgnored(id) else { return }
        withAnimation(.snappy(duration: 0.2)) { model.settings.ignoredApps.append(id) }
    }

    private func remove(_ id: String) {
        withAnimation(.snappy(duration: 0.2)) { model.settings.ignoredApps.removeAll { $0 == id } }
    }
}

private struct AppEntry: Identifiable {
    let id: String
    let name: String
    let icon: NSImage?

    /// Looks the app up by its bundle identifier. Without an icon, it is not installed.
    @MainActor init(id: String) {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
        self.id = id
        name = url.map { FileManager.default.displayName(atPath: $0.path).replacing(/\.app$/, with: "") } ?? id
        icon = url.map { NSWorkspace.shared.icon(forFile: $0.path) }
    }

    /// Apps with a Dock icon that are running, without WindRunner itself.
    @MainActor static var open: [AppEntry] {
        let ids = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.compactMap(\.bundleIdentifier)
        return Set(ids).subtracting([Bundle.main.bundleIdentifier ?? ""]).map(AppEntry.init)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

private struct AppRow<Action: View>: View {
    let app: AppEntry
    @ViewBuilder let action: Action

    var body: some View {
        HStack(spacing: 10) {
            if let icon = app.icon {
                Image(nsImage: icon).resizable().frame(width: 26, height: 26)
            } else {
                Image(systemName: "app.dashed").font(.title2).foregroundStyle(.secondary).frame(width: 26, height: 26)
            }
            Text(app.name).font(Theme.body).lineLimit(1)
            if app.icon == nil { Text("Not installed").font(Theme.note).foregroundStyle(.secondary) }
            Spacer(minLength: 12)
            action.controlSize(.small)
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
    }
}

private struct AppDivider: View {
    var body: some View { Divider().padding(.leading, 48).padding(.trailing, 12) }
}
