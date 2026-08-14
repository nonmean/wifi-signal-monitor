import AppKit

// CLI commands (--status/--show/--quit/--set-*); exits for pure-CLI calls.
CLI.run()

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()

