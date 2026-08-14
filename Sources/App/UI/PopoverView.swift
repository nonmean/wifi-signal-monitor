import AppKit
import SwiftUI

enum ChartRange: String, CaseIterable, Identifiable {
    case twentyFourHours = "24 hours"
    case sevenDays = "7 days"
    case fourWeeks = "4 weeks"
    var id: String { rawValue }

    var xLabels: XLabelStyle {
        switch self {
        case .twentyFourHours: return .hour
        case .sevenDays: return .weekday
        case .fourWeeks: return .monthDay
        }
    }

    var days: Int {
        switch self {
        case .twentyFourHours: return 1
        case .sevenDays: return 7
        case .fourWeeks: return 28
        }
    }

    var bucketSeconds: TimeInterval {
        switch self {
        case .twentyFourHours: return 60
        case .sevenDays: return 1800
        case .fourWeeks: return 7200
        }
    }
}

struct PopoverView: View {
    @EnvironmentObject private var model: AppModel

    @State private var range: ChartRange = .sevenDays
    @State private var series: [SeriesPoint] = []
    @State private var stats = SignalStats.empty
    @State private var isLoading = false
    @State private var lastChartReload = Date.distantPast

    @AppStorage("samplingInterval") private var samplingInterval = 5
    @AppStorage("showDBmInMenuBar") private var showDBmInMenuBar = false
    @AppStorage("showNetworkName") private var showNetworkName = false
    @State private var launchAtLogin = LaunchAtLogin.isInstalled

    var body: some View {
        VStack(spacing: 14) {
            header
            chartSection
            Divider()
            settingsSection
        }
        .padding(16)
        .frame(width: 380, height: 460)
        .onAppear { reloadChart(force: true) }
        .onReceive(NotificationCenter.default.publisher(for: .signalUpdated)) { _ in
            reloadChart(force: false)
        }
        .onReceive(NotificationCenter.default.publisher(for: .popoverOpened)) { _ in
            launchAtLogin = LaunchAtLogin.isInstalled
            reloadChart(force: true)
        }
        .onChange(of: range) { _, _ in reloadChart(force: true) }
        .onChange(of: showDBmInMenuBar) { _, _ in
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
        .onChange(of: showNetworkName) { _, enabled in
            SSIDFallback.invalidate()
            if enabled { SSIDAccess.shared.requestIfNeeded() }
            NotificationCenter.default.post(name: .refreshRequested, object: nil)
        }
        .onChange(of: launchAtLogin) { _, enabled in
            if enabled {
                try? LaunchAtLogin.install()
            } else {
                try? LaunchAtLogin.uninstall()
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            SignalBarsView(rssi: model.current.rssi, size: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.current.ssid ?? (model.current.connected ? "Unknown Network" : "Not Connected"))
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
                Text(statusLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(formatRSSI(model.current.rssi))
                    .font(.system(size: 24, weight: .semibold, design: .rounded).monospacedDigit())
                Text(SignalQuality.quality(for: model.current.rssi).label)
                    .font(.caption)
                    .foregroundStyle(SignalQuality.quality(for: model.current.rssi).color)
            }
        }
    }

    private var statusLine: String {
        var parts: [String] = []
        if let noise = model.current.noise { parts.append("Noise \(noise) dBm") }
        if let ch = model.current.channel { parts.append("Ch \(ch)") }
        if let rate = model.current.txRate { parts.append(formatRate(rate)) }
        if let u = model.lastUpdated { parts.append(u.formatted(date: .omitted, time: .shortened)) }
        return parts.joined(separator: " · ")
    }

    // MARK: - Chart

    private var chartSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Picker("Range", selection: $range) {
                    ForEach(ChartRange.allCases) { r in
                        Text(r.rawValue).tag(r)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 190)
                Spacer()
                if stats.count > 0 {
                    Text("avg \(stats.avg ?? 0) · min \(stats.min ?? 0) · max \(stats.max ?? 0) dBm")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            if isLoading {
                HStack {
                    Spacer()
                    ProgressView().controlSize(.small)
                    Spacer()
                }
                .frame(height: 150)
            } else if series.isEmpty {
                VStack(spacing: 6) {
                    Text("No signal history yet")
                        .font(.callout)
                    Text("Samples are recorded every \(intervalLabel(samplingInterval)) while the app runs.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, minHeight: 150)
            } else {
                RssiChartView(series: series, color: .blue,
                              xLabels: range.xLabels,
                              timeRange: chartWindow)
                    .frame(height: 150)
            }
        }
    }

    private var chartWindow: ClosedRange<Date> {
        let now = Date()
        return now.addingTimeInterval(-86_400 * Double(range.days)) ... now
    }

    private func reloadChart(force: Bool) {
        guard force || Date().timeIntervalSince(lastChartReload) > 20 else { return }
        lastChartReload = Date()
        if series.isEmpty { isLoading = true }
        let range = self.range
        let store = model.store
        let now = Date()
        let interval = DateInterval(start: now.addingTimeInterval(-86_400 * Double(range.days)), end: now)
        DispatchQueue.global(qos: .userInitiated).async {
            let samples = store.loadSync(interval: interval)
            var pts = Aggregation.series(from: samples,
                                         windowStart: interval.start.timeIntervalSince1970,
                                         bucketSeconds: range.bucketSeconds,
                                         now: now.timeIntervalSince1970)
            if pts.count > 600 { pts = Aggregation.downsample(pts, to: 600) }
            let st = Aggregation.stats(from: samples)
            DispatchQueue.main.async {
                self.series = pts
                self.stats = st
                self.isLoading = false
            }
        }
    }

    // MARK: - Settings

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Sample every")
                Spacer()
                Picker("Sampling", selection: $samplingInterval) {
                    Text("1 s").tag(1)
                    Text("5 s").tag(5)
                    Text("10 s").tag(10)
                    Text("30 s").tag(30)
                    Text("60 s").tag(60)
                    Text("3 min").tag(180)
                    Text("5 min").tag(300)
                    Text("10 min").tag(600)
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .frame(width: 90)
            }
            Toggle("Show dBm in menu bar", isOn: $showDBmInMenuBar)
            VStack(alignment: .leading, spacing: 2) {
                Toggle("Show network name", isOn: $showNetworkName)
                Text(showNetworkName
                     ? "Uses Location permission to read the Wi-Fi network name."
                     : "Network name stays hidden for privacy.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Toggle("Start at login", isOn: $launchAtLogin)
            HStack {
                Button("Open Data Folder…") {
                    try? FileManager.default.createDirectory(at: Paths.appSupportDir, withIntermediateDirectories: true)
                    NSWorkspace.shared.open(Paths.appSupportDir)
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .font(.callout)
    }
}

extension SignalQuality {
    var color: Color {
        switch self {
        case .disconnected: return .gray
        case .poor: return .red
        case .fair: return .orange
        case .good: return .yellow
        case .excellent: return .green
        }
    }
}
