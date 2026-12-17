import SwiftUI
import WindRunnerCore

/// The version, and a button that looks for a newer one on GitHub.
///
/// This is WindRunner's only network request, and it is made only when the button is clicked.
struct UpdateCheck: View {
    private enum Status: Equatable { case idle, checking, upToDate, available(AppVersion), failed }

    @State private var status = Status.idle

    // The feed rather than the API, which allows few requests per address and so fails behind shared proxies.
    private static let releases = URL(string: "https://github.com/TolemyW/windrunner/releases.atom")!
    private static let downloads = URL(string: "https://github.com/TolemyW/windrunner/releases/tag/")!

    var body: some View {
        HStack(spacing: 10) {
            Text("Version \(AppInfo.version)").foregroundStyle(.secondary)
            switch status {
            case .available(let version):
                Button("Download \(version.description)…") { NSWorkspace.shared.open(Self.downloads.appending(path: "v\(version)")) }
                    .buttonStyle(.borderedProminent)
                Text("A new version is available.").foregroundStyle(.secondary)
            default:
                Button("Check for Updates") { Task { await check() } }.disabled(status == .checking)
                switch status {
                case .checking: ProgressView().controlSize(.small)
                case .upToDate: Text("This is the newest version.").foregroundStyle(.secondary)
                case .failed: Text("Could not reach GitHub. Try again later.").foregroundStyle(.orange)
                default: EmptyView()
                }
            }
        }
        .font(Theme.note)
    }

    private func check() async {
        status = .checking
        do {
            // Ephemeral, so that nothing is stored or sent along.
            let (data, response) = try await URLSession(configuration: .ephemeral).data(from: Self.releases)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            if let newest = AppVersion.newest(inFeed: String(decoding: data, as: UTF8.self)), let current = AppVersion(AppInfo.version), newest > current {
                status = .available(newest)
            } else {
                status = .upToDate
            }
        } catch {
            status = .failed
        }
    }
}
