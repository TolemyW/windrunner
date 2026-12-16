// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WindRunner",
    platforms: [.macOS(.v14)],
    targets: [
        // Pure logic: geometry, commands, settings. No permissions, fully unit tested.
        .target(name: "WindRunnerCore"),
        // The menu bar app and everything that talks to macOS.
        .executableTarget(name: "WindRunner", dependencies: ["WindRunnerCore"]),
        .testTarget(name: "WindRunnerCoreTests", dependencies: ["WindRunnerCore"]),
    ]
)
