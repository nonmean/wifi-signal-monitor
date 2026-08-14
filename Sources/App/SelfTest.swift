import Foundation

enum SelfTest {
    /// Exercise the data pipeline headlessly and print results to stdout.
    static func run() -> Never {
        print("WiFi Signal Monitor self-test")
        let snap = WifiMonitor.snapshot()
        let iface = snap.interfaceName ?? "nil"
        let ssid = snap.ssid ?? "nil"
        let rssi = snap.rssi.map { "\($0)" } ?? "nil"
        let noise = snap.noise.map { "\($0)" } ?? "nil"
        let channel = snap.channel.map { "\($0)" } ?? "nil"
        let rate = snap.txRate.map { "\($0)" } ?? "nil"
        print("snapshot: iface=\(iface) ssid=\(ssid) rssi=\(rssi) noise=\(noise) channel=\(channel) txRate=\(rate) connected=\(snap.connected)")

        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("wsm-selftest-\(UUID().uuidString)", isDirectory: true)
        let store = HistoryStore(dir: tmp.appendingPathComponent("history", isDirectory: true))
        let sample = SignalSample(t: snap.sampledAt, ssid: snap.ssid, rssi: snap.rssi,
                                  noise: snap.noise, channel: snap.channel,
                                  txRate: snap.txRate, connected: snap.connected)
        store.appendSync(sample)
        let loaded = store.loadSync()

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let json = String(data: (try? encoder.encode(sample)) ?? Data(), encoding: .utf8) ?? "{}"
        print("sample: \(json)")
        print("roundtrip count: \(loaded.count)")
        print(loaded.count == 1 ? "SELFTEST OK" : "SELFTEST FAILED")
        exit(loaded.count == 1 ? 0 : 1)
    }
}
