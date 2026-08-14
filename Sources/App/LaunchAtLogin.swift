import Darwin
import Foundation

/// Installs/removes a LaunchAgent so sampling keeps running after login.
enum LaunchAtLogin {
    static var plistURL: URL { Paths.launchAgentPlist }

    static var isInstalled: Bool {
        FileManager.default.fileExists(atPath: plistURL.path)
    }

    static func install() throws {
        try writePlist()
        try runLaunchCtl(["bootstrap", "gui/\(getuid())", plistURL.path])
    }

    private static func writePlist() throws {
        guard let exe = Bundle.main.executablePath else {
            throw NSError(domain: "LaunchAtLogin", code: 1, userInfo: [NSLocalizedDescriptionKey: "No executable path"])
        }
        try FileManager.default.createDirectory(at: Paths.logDir, withIntermediateDirectories: true)
        let dict: [String: Any] = [
            "Label": Paths.appBundleID,
            "ProgramArguments": [exe],
            "RunAtLoad": true,
            "ProcessType": "Interactive",
            "StandardOutPath": Paths.logDir.appendingPathComponent("stdout.log").path,
            "StandardErrorPath": Paths.logDir.appendingPathComponent("stderr.log").path,
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0)
        try FileManager.default.createDirectory(at: plistURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: plistURL, options: .atomic)
    }

    /// If a LaunchAgent exists but points at a different copy of the app
    /// (e.g. after moving from a build folder to /Applications), re-point it
    /// by rewriting the plist only — the running job is left untouched and
    /// the new path is used from the next login onward.
    static func updatePathIfNeeded() {
        guard isInstalled,
              let exe = Bundle.main.executablePath,
              let installed = installedExecutablePath(),
              installed != exe else { return }
        try? FileManager.default.removeItem(at: plistURL)
        try? writePlist()
    }

    static func installedExecutablePath() -> String? {
        guard let data = try? Data(contentsOf: plistURL),
              let dict = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let args = dict["ProgramArguments"] as? [String] else { return nil }
        return args.first
    }

    static func uninstall() throws {
        if isInstalled {
            try? runLaunchCtl(["bootout", "gui/\(getuid())/\(Paths.appBundleID)"])
            try? FileManager.default.removeItem(at: plistURL)
        }
    }

    private static func runLaunchCtl(_ args: [String]) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        p.arguments = args
        try p.run()
        p.waitUntilExit()
    }
}
