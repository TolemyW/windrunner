import AppKit

if let exitCode = CommandLineTool.run(Array(CommandLine.arguments.dropFirst())) { exit(exitCode) }

let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
