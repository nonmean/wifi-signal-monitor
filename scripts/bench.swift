import Darwin
import Foundation

// MARK: - helpers

func timeIt(_ label: String, iterations: Int, warmup: Int = 3, _ body: () -> Void) {
    for _ in 0..<warmup { body() }
    let start = DispatchTime.now()
    for _ in 0..<iterations { body() }
    let end = DispatchTime.now()
    let perOpUs = Double(end.uptimeNanoseconds - start.uptimeNanoseconds) / Double(iterations) / 1000.0
    print(String(format: "%-46@ %10.1f us/op", label as NSString, perOpUs))
}

func rssi(for i: Int) -> Int { -35 - (i % 45) }

func makeHistory(dir: URL, samples: Int, interval: Double, start: TimeInterval) {
    var lines: [String] = []
    lines.reserveCapacity(samples)
    for i in 0..<samples {
        let t = start + Double(i) * interval
        lines.append("{\"t\":\(t),\"ssid\":null,\"rssi\":\(rssi(for: i)),\"noise\":-90,\"channel\":48,\"txRate\":866.0,\"connected\":true}")
    }
    let url = dir.appendingPathComponent("history-bench.jsonl")
    try! lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
}

// MARK: - run

@main
struct BenchMain {
    static func main() {
    // MARK: - run
    
    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("wsm-bench-\(UUID().uuidString)", isDirectory: true)
    try! FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmp) }
    
    print("== WiFi Signal Monitor benchmark (current code) ==")
    
    // 1. Full snapshot: CoreWLAN read + SSID fallback (networksetup spawns in current code)
    var snap = NetworkSnapshot()
    timeIt("WifiMonitor.snapshot() (CoreWLAN + fallback)", iterations: 200) {
        snap = WifiMonitor.snapshot()
    }
    print("   -> iface=\(snap.interfaceName ?? "-") rssi=\(snap.rssi ?? -999) ssid=\(snap.ssid ?? "nil")")
    
    // 2. The networksetup subprocess alone
    timeIt("networksetup subprocess (SSID fallback)", iterations: 20) {
        _ = SSIDFallback.read(interface: "en1")
    }
    
    // 3. History append
    let store = HistoryStore(dir: tmp.appendingPathComponent("hist", isDirectory: true))
    var sample = SignalSample(t: Date().timeIntervalSince1970, ssid: "Bench", rssi: -55, noise: -90,
                              channel: 48, txRate: 866, connected: true)
    timeIt("HistoryStore.appendSync (JSONL append + prune)", iterations: 1000) {
        store.appendSync(sample)
        sample.t += 5
    }
    
    // 4. Encode + atomic write (writeCurrent equivalent)
    let enc = JSONEncoder()
    let cur = WidgetSummary.Current(ssid: "Bench", rssi: -55, noise: -90, channel: 48, txRate: 866,
                                    connected: true, sampledAt: Date().timeIntervalSince1970)
    let outFile = tmp.appendingPathComponent("current.json")
    timeIt("encode + atomic write (current.json)", iterations: 500) {
        let data = try! enc.encode(cur)
        try! data.write(to: outFile, options: .atomic)
    }
    
    // 5. 7-day reload + aggregation at different sampling rates
    func benchLoad(label: String, interval: Double, iters: Int) {
        let start = Date().addingTimeInterval(-7 * 86_400).timeIntervalSince1970
        let samples = 7 * 86_400 / Int(interval)
        let dir = tmp.appendingPathComponent("h\(Int(interval))", isDirectory: true)
        try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        makeHistory(dir: dir, samples: samples, interval: interval, start: start)
        let s = HistoryStore(dir: dir)
        let range = DateInterval(start: Date(timeIntervalSince1970: start), end: Date())
        var loaded: [SignalSample] = []
        timeIt("loadSync 7d @\(Int(interval))s (\(samples) samples)", iterations: iters) {
            loaded = s.loadSync(interval: range)
        }
        if interval >= 60 {
            var pts: [SeriesPoint] = []
            timeIt("  + series/stats agg", iterations: iters) {
                pts = Aggregation.series(from: loaded, windowStart: start, bucketSeconds: 1800,
                                         now: Date().timeIntervalSince1970)
                _ = Aggregation.stats(from: loaded)
            }
            print("    -> \(pts.count) widget points")
        }
    }
    benchLoad(label: "5s", interval: 5, iters: 3)
    benchLoad(label: "60s", interval: 60, iters: 5)    }
}

