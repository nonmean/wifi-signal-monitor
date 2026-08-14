import Foundation

/// Filesystem locations shared by the app and the widget.
enum Paths {
    static let appBundleID = "com.wifisignal.monitor"
    static let widgetBundleID = "com.wifisignal.monitor.widget"

    /// The app is *not* sandboxed, so it can write anywhere in the user domain.
    static var appSupportDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("WifiSignalMonitor", isDirectory: true)
    }

    /// Per-day JSONL history files (the app's own copy).
    static var historyDir: URL {
        appSupportDir.appendingPathComponent("history", isDirectory: true)
    }

    /// The widget extension runs sandboxed and can only read its own
    /// container, so the app mirrors data into it.
    static var widgetDataDir: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Containers/\(widgetBundleID)/Data/Library/Application Support", isDirectory: true)
            .appendingPathComponent("WifiSignalMonitor", isDirectory: true)
    }

    static var currentFile: URL { appSupportDir.appendingPathComponent("current.json") }
    static var summaryFile: URL { appSupportDir.appendingPathComponent("summary.json") }
    static var widgetCurrentFile: URL { widgetDataDir.appendingPathComponent("current.json") }
    static var widgetSummaryFile: URL { widgetDataDir.appendingPathComponent("summary.json") }

    static var lockFile: URL {
        appSupportDir.appendingPathComponent("instance.lock")
    }

    static var commandDir: URL {
        appSupportDir.appendingPathComponent("commands", isDirectory: true)
    }

    static var statusFile: URL {
        appSupportDir.appendingPathComponent("command-status.json")
    }

    static var launchAgentPlist: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(appBundleID).plist", isDirectory: false)
    }

    static var logDir: URL { appSupportDir.appendingPathComponent("logs", isDirectory: true) }

    static func ensureDirectories() {
        for d in [historyDir, widgetDataDir, logDir] {
            try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        }
    }
}
