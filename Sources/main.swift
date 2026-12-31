import AppKit

if CommandLine.arguments.contains("--self-test") { exit(selfTest() ? 0 : 1) }

let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
