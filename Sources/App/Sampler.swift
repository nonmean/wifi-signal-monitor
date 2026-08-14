import Foundation
import os
import WidgetKit

enum Settings {
    static var samplingInterval: Int {
        let v = UserDefaults.standard.integer(forKey: "samplingInterval")
        return v > 0 ? v : 5
    }
}

/// Periodically samples Wi-Fi and persists history + widget payloads.
final class Sampler {
    private weak var model: AppModel?
    private let store: HistoryStore
    private var timer: Timer?
    private let queue = DispatchQueue(label: "com.wifisignal.monitor.sampler", qos: .utility)
    /// The 7-day reload + aggregation (~0.3 s) runs here so it never delays
    /// the next sampling tick.
    private let summaryQueue = DispatchQueue(label: "com.wifisignal.monitor.summary", qos: .utility)
    private var lastSummaryWrite: TimeInterval = 0
    private var lastWidgetReload: TimeInterval = 0
    private var isFirstTick = true
    private var currentInterval = -1
    private let log = Logger(subsystem: "com.wifisignal.monitor", category: "sampler")

    init(model: AppModel) {
        self.model = model
        self.store = model.store
    }

    func start() {
        guard timer == nil else { return }
        NotificationCenter.default.addObserver(self,
                                               selector: #selector(settingsChanged),
                                               name: UserDefaults.didChangeNotification,
                                               object: nil)
        NotificationCenter.default.addObserver(self,
                                               selector: #selector(refreshRequested),
                                               name: .refreshRequested,
                                               object: nil)
        currentInterval = Settings.samplingInterval
        schedule(interval: TimeInterval(currentInterval))
        tick() // sample immediately on launch
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func schedule(interval: TimeInterval) {
        timer?.invalidate()
        let t = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    @objc private func refreshRequested() {
        tick() // re-sample right away (e.g. network-name toggle or location grant)
    }

    @objc private func settingsChanged() {
        let iv = Settings.samplingInterval
        guard iv != currentInterval, iv > 0 else { return }
        currentInterval = iv
        DispatchQueue.main.async { [weak self] in
            self?.schedule(interval: TimeInterval(iv))
        }
    }

    func tick() {
        queue.async { [weak self] in
            guard let self else { return }
            let now = Date().timeIntervalSince1970

            let snap = WifiMonitor.snapshot()
            let sample = SignalSample(t: snap.sampledAt,
                                      ssid: snap.ssid,
                                      rssi: snap.rssi,
                                      noise: snap.noise,
                                      channel: snap.channel,
                                      txRate: snap.txRate,
                                      connected: snap.connected)
            self.store.append(sample)
            self.store.writeCurrent(snap)

            if self.isFirstTick || now - self.lastSummaryWrite > 60 {
                self.isFirstTick = false
                self.lastSummaryWrite = now
                let ts = now
                self.summaryQueue.async {
                    self.store.writeSummary(now: Date(timeIntervalSince1970: ts))
                }
            }

            if now - self.lastWidgetReload > 900 {
                self.lastWidgetReload = now
                WidgetCenter.shared.reloadAllTimelines()
            }

            DispatchQueue.main.async {
                self.model?.update(snap)
            }
        }
    }
}
