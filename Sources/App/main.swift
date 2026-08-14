import AppKit

// Headless pipeline check: prints the current snapshot + a store round-trip.
if CommandLine.arguments.contains("--selftest") {
    SelfTest.run()
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
