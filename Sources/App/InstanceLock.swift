import Darwin
import Foundation

/// PID-file based single-instance guard. The LaunchAgent can start a copy at
/// login while the user also opens the app manually; only one may sample.
enum InstanceLock {
    static var url: URL { Paths.lockFile }

    /// True when a live process holds the lock (used by the CLI).
    static func isLockedByLiveProcess() -> Bool {
        guard let data = try? String(contentsOf: url, encoding: .utf8),
              let pid = Int(data.trimmingCharacters(in: .whitespacesAndNewlines)) else { return false }
        return processAlive(pid)
    }

    /// Returns true if this process may run (takes over the lock), false if a
    /// live instance already holds it.
    static func claim() -> Bool {
        try? FileManager.default.createDirectory(at: Paths.appSupportDir, withIntermediateDirectories: true)
        if let data = try? String(contentsOf: url, encoding: .utf8),
           let pid = Int(data.trimmingCharacters(in: .whitespacesAndNewlines)) {
            if processAlive(pid) { return false }
        }
        do {
            try String(ProcessInfo.processInfo.processIdentifier)
                .write(to: url, atomically: true, encoding: .utf8)
            return true
        } catch {
            return true // cannot lock; proceed anyway
        }
    }

    static func release() {
        try? FileManager.default.removeItem(at: url)
    }

    private static func processAlive(_ pid: Int) -> Bool {
        if kill(pid_t(pid), 0) == 0 { return true }
        return errno != ESRCH // EPERM etc. means it exists
    }
}
