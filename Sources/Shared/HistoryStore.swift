import Foundation
import os

/// Append-only per-day JSONL history with 7-day retention, plus the small
/// JSON payloads the widget reads.
final class HistoryStore {
    static let retentionDays: Int = 28
    /// Window aggregated for the widget payload (widget charts stay at 7 days).
    static let summaryDays: Int = 7

    let dir: URL
    private var lastPrune: TimeInterval = 0
    private let log = Logger(subsystem: "com.wifisignal.monitor", category: "history")
    private let queue = DispatchQueue(label: "com.wifisignal.monitor.history", qos: .utility)
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(dir: URL = Paths.historyDir) {
        self.dir = dir
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    // MARK: - Appending

    private static func dayFileName(for t: TimeInterval) -> String {
        "history-" + Date(timeIntervalSince1970: t).dayKey + ".jsonl"
    }

    /// Append one sample asynchronously and prune old day files.
    func append(_ sample: SignalSample) {
        queue.async { [self] in
            appendSync(sample)
        }
    }

    func appendSync(_ sample: SignalSample) {
        do {
            let url = dir.appendingPathComponent(Self.dayFileName(for: sample.t))
            let line = String(data: try encoder.encode(sample), encoding: .utf8)! + "\n"
            if !FileManager.default.fileExists(atPath: url.path) {
                FileManager.default.createFile(atPath: url.path, contents: nil)
            }
            let handle = try FileHandle(forWritingTo: url)
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: Data(line.utf8))
            prune()
        } catch {
            log.error("append failed: \(error.localizedDescription)")
        }
    }

    /// Delete day files older than `retentionDays`.
    /// Delete day files older than retentionDays. Directory scans are
    /// throttled to once a minute (they run on every append otherwise).
    private func prune() {
        let now = Date().timeIntervalSince1970
        guard now - lastPrune > 60 else { return }
        lastPrune = now
        let cutoff = now - Double(Self.retentionDays) * 86_400
        guard let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return }
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd"
        parser.timeZone = .current
        for f in files where f.pathExtension == "jsonl" {
            let dayStr = f.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "history-", with: "")
            guard let day = parser.date(from: dayStr)?.timeIntervalSince1970, day < cutoff else { continue }
            try? FileManager.default.removeItem(at: f)
        }
    }

    // MARK: - Loading

    /// Load samples inside the given interval (default: last `retentionDays`).
    /// Read-only; call from a background queue for large windows.
    func loadSync(interval: DateInterval? = nil) -> [SignalSample] {
        let start = interval?.start ?? Date().addingTimeInterval(-Double(Self.retentionDays) * 86_400)
        let end = interval?.end ?? Date()
        guard let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return [] }
        var out: [SignalSample] = []
        for f in files where f.pathExtension == "jsonl" {
            guard let data = try? Data(contentsOf: f),
                  let text = String(data: data, encoding: .utf8) else { continue }
            for line in text.split(separator: "\n") {
                guard let s = try? decoder.decode(SignalSample.self, from: Data(line.utf8)) else { continue }
                if s.t >= start.timeIntervalSince1970 && s.t <= end.timeIntervalSince1970 {
                    out.append(s)
                }
            }
        }
        return out.sorted { $0.t < $1.t }
    }

    var dayFileCount: Int {
        (try? FileManager.default.contentsOfDirectory(atPath: dir.path))?
            .filter { $0.hasSuffix(".jsonl") }.count ?? 0
    }

    // MARK: - Current + widget payload

    func writeCurrent(_ snap: NetworkSnapshot) {
        let cur = WidgetSummary.Current(ssid: snap.ssid, rssi: snap.rssi, noise: snap.noise,
                                        channel: snap.channel, txRate: snap.txRate,
                                        connected: snap.connected, sampledAt: snap.sampledAt)
        writeJSON(cur, to: Paths.currentFile)
    }

    func loadCurrent() -> WidgetSummary.Current? {
        guard let data = try? Data(contentsOf: Paths.currentFile) else { return nil }
        return try? decoder.decode(WidgetSummary.Current.self, from: data)
    }

    func loadCurrentSnapshot() -> NetworkSnapshot? {
        guard let c = loadCurrent() else { return nil }
        return NetworkSnapshot(ssid: c.ssid, rssi: c.rssi, noise: c.noise, channel: c.channel,
                               txRate: c.txRate, connected: c.connected, sampledAt: c.sampledAt)
    }

    /// Aggregate the last 7 days and write `summary.json` (app + widget mirror).
    func writeSummary(now: Date = Date()) {
        let start = now.addingTimeInterval(-Double(Self.summaryDays) * 86_400)
        let samples = loadSync(interval: DateInterval(start: start, end: now))
        let series = Aggregation.series(from: samples,
                                        windowStart: start.timeIntervalSince1970,
                                        bucketSeconds: 1800,   // 30-minute buckets -> ~336 points
                                        now: now.timeIntervalSince1970)
        let stats = Aggregation.stats(from: samples)
        let current = loadCurrent() ?? WidgetSummary.Current(ssid: nil, rssi: nil, noise: nil,
                                                             channel: nil, txRate: nil,
                                                             connected: false, sampledAt: now.timeIntervalSince1970)
        let summary = WidgetSummary(updated: now.timeIntervalSince1970,
                                    current: current, series: series, stats: stats)
        writeJSON(summary, to: Paths.summaryFile)
        writeJSON(summary, to: Paths.widgetSummaryFile)
    }

    private func writeJSON<T: Encodable>(_ value: T, to url: URL) {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try encoder.encode(value)
            try data.write(to: url, options: .atomic)
        } catch {
            log.error("write \(url.lastPathComponent) failed: \(error.localizedDescription)")
        }
    }
}
