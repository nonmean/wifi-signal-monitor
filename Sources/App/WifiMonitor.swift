import CoreWLAN
import Foundation

enum WifiMonitor {
    /// Read the current Wi-Fi state from the system (CoreWLAN, with a
    /// `networksetup` fallback for the network name).
    static func snapshot() -> NetworkSnapshot {
        var snap = NetworkSnapshot()

        if let iface = CWWiFiClient.shared().interface() {
            snap.interfaceName = iface.interfaceName
            snap.ssid = iface.ssid()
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
    static func read(interface: String) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
        p.arguments = ["-getairportnetwork", interface]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = Pipe()
        do { try p.run() } catch { return nil }
        p.waitUntilExit()
        guard let data = try? out.fileHandleForReading.readToEnd(),
              let text = String(data: data, encoding: .utf8),
              let range = text.range(of: "Current Wi-Fi Network: ") else { return nil }
        let name = text[range.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }
}
