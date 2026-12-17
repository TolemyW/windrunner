import Foundation

/// A version such as 0.1.0, written in release tags as v0.1.0.
public struct AppVersion: Comparable, CustomStringConvertible, Sendable {
    public let major, minor, patch: Int

    public init?(_ text: String) {
        let parts = (text.hasPrefix("v") ? text.dropFirst() : text[...]).split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { part in part.allSatisfy { "0"..."9" ~= $0 } ? Int(part) : nil }
        guard parts.count == 3, numbers.count == 3 else { return nil }
        (major, minor, patch) = (numbers[0], numbers[1], numbers[2])
    }

    public var description: String { "\(major).\(minor).\(patch)" }

    public static func < (a: AppVersion, b: AppVersion) -> Bool {
        (a.major, a.minor, a.patch) < (b.major, b.minor, b.patch)
    }

    /// The newest version in the Atom feed of a GitHub repository's releases, or `nil` if there is none yet.
    ///
    /// Previews count, because all versions before 1.0 are published as previews.
    public static func newest(inFeed feed: String) -> AppVersion? {
        // Release notes are escaped in the feed, so links in them do not match.
        feed.matches(of: /<link [^>]*href="[^"]*\/releases\/tag\/([^"\/]+)"/).compactMap { AppVersion(String($0.1)) }.max()
    }
}
