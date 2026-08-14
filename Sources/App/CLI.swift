import Foundation

/// Command-line interface on the app binary, used to manage the headless
/// background agent:
///
///   WifiSignalMonitor --status
///   WifiSignalMonitor --show
///   WifiSignalMonitor --quit
///   WifiSignalMonitor --set-interval 30
///   WifiSignalMonitor --set-login on|off
///   WifiSignalMonitor --set-menu-bar on|off
enum CLI {
    static func run() {
        let args = CommandLine.arguments

        if args.contains("--selftest") { SelfTest.run() }

        if let idx = args.firstIndex(of: "--set-interval"), idx + 1 < args.count,
           let v = Int(args[idx + 1]), v > 0 {
            UserDefaults.standard.set(v, forKey: "samplingInterval")
            print("sampling interval set to \(v) s")
            exit(0)
        }

        if let idx = args.firstIndex(of: "--set-login"), idx + 1 < args.count {
            switch args[idx + 1] {
            case "on":
                try? LaunchAtLogin.install()
                print("start at login: enabled")
                exit(0)
            case "off":
                try? LaunchAtLogin.uninstall()
                print("start at login: disabled")
                exit(0)
            default: break
            }
        }

        if let idx = args.firstIndex(of: "--set-menu-bar"), idx + 1 < args.count {
            let enabled = (args[idx + 1] == "on")
            UserDefaults.standard.set(enabled, forKey: "menuBarEnabled")
            send(.init(action: "menuBar", enabled: enabled))
            print("menu bar icon: \(enabled ? "enabled" : "hidden")")
            exit(0)
        }

        if args.contains("--quit") {
            send(.init(action: "quit"))
            print("quit requested")
            exit(0)
        }

        if args.contains("--status") {
            print(statusJSON())
            exit(0)
        }

        if args.contains("--show") || args.contains("--open-window") {
            if args.contains("--show"), InstanceLock.isLockedByLiveProcess() {
                send(.init(action: "showWindow"))
                print("window requested on the running instance")
                exit(0)
            }
            AppFlags.openWindow = true
            return // fall through: launch the app and open its window
        }
    }

    /// Write a command file for the running app to pick up.
    static func send(_ cmd: Command) {
        try? FileManager.default.createDirectory(at: Paths.commandDir, withIntermediateDirectories: true)
        let url = Paths.commandDir.appendingPathComponent("cmd-\(UUID().uuidString).json")
        if let data = try? JSONEncoder().encode(cmd) {
            try? data.write(to: url, options: .atomic)
        }
    }

    static func statusJSON() -> String {
        let snap = WifiMonitor.snapshot()
        let current = HistoryStore().loadCurrentSnapshot()
        struct Out: Codable {
            var running: Bool
            var pid: Int?
            var sampledAt: TimeInterval?
            var ssid: String?
            var rssi: Int?
            var noise: Int?
            var channel: Int?
            var txRate: Double?
            var connected: Bool
            var historyDays: Int
            var samplingInterval: Int
            var menuBarEnabled: Bool
            var launchAtLogin: Bool
        }
        let out = Out(
            running: InstanceLock.isLockedByLiveProcess(),
            pid: (try? String(contentsOf: Paths.lockFile, encoding: .utf8)).flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) },
            sampledAt: current?.sampledAt ?? snap.sampledAt,
            ssid: current?.ssid ?? snap.ssid,
            rssi: current?.rssi ?? snap.rssi,
            noise: current?.noise ?? snap.noise,
            channel: current?.channel ?? snap.channel,
            txRate: current?.txRate ?? snap.txRate,
            connected: current?.connected ?? snap.connected,
            historyDays: HistoryStore().dayFileCount,
            samplingInterval: Settings.samplingInterval,
            menuBarEnabled: UserDefaults.standard.bool(forKey: "menuBarEnabled"),
            launchAtLogin: LaunchAtLogin.isInstalled
        )
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return String(data: (try? enc.encode(out)) ?? Data(), encoding: .utf8) ?? "{}"
    }
}

enum AppFlags {
    static var openWindow = false
}
