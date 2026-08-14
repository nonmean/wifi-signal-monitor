import CoreWLAN
import Foundation

enum WifiMonitor {
    private static let client = CWWiFiClient.shared()
    private static var cachedInterface: CWInterface?
    /// Read the current Wi-Fi state from the system (CoreWLAN, with a
    /// `networksetup` fallback for the network name).
    static func snapshot() -> NetworkSnapshot {
        var snap = NetworkSnapshot()

        let iface = cachedInterface ?? client.interface()
        if let iface = iface {
            cachedInterface = iface
            snap.interfaceName = iface.interfaceName
            snap.ssid = UserDefaults.standard.bool(forKey: "showNetworkName") ? iface.ssid() : nil
            let r = iface.rssiValue()
            snap.rssi = (r < 0) ? r : nil
            let n = iface.noiseMeasurement()
            snap.noise = (n < 0) ? n : nil
            snap.channel = iface.wlanChannel()?.channelNumber
            let rate = iface.transmitRate()
            snap.txRate = (rate > 0) ? rate : nil
        }

        if snap.ssid == nil, let ifname = snap.interfaceName {
            snap.ssid = SSIDFallback.read(interface: ifname)
        }

        snap.connected = snap.rssi != nil && snap.interfaceName != nil
        return snap
    }
}

enum SSIDFallback {
    private static var cachedName: String?
    private static var cachedAt: TimeInterval = 0
    private static let cacheTTL: TimeInterval = 60

    /// Clear the cache so the next read happens immediately (used when the
    /// user toggles "Show network name").
    static func invalidate() {
        cachedName = nil
        cachedAt = 0
    }

    /// Spawning networksetup is expensive (~60 ms), so it only happens when
    /// the user enabled "Show network name" and at most once a minute.
    static func read(interface: String) -> String? {
        let now = Date().timeIntervalSince1970
        if now - cachedAt < cacheTTL { return cachedName }

        var name: String?
        if UserDefaults.standard.bool(forKey: "showNetworkName") {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
            p.arguments = ["-getairportnetwork", interface]
            let out = Pipe()
            p.standardOutput = out
            p.standardError = Pipe()
            do { try p.run() } catch { return nil }
            p.waitUntilExit()
            if let data = try? out.fileHandleForReading.readToEnd(),
               let text = String(data: data, encoding: .utf8),
               let range = text.range(of: "Current Wi-Fi Network: ") {
                name = text[range.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
                if name?.isEmpty ?? true { name = nil }
            }
        }
        cachedName = name
        cachedAt = now
        return name
    }
}

