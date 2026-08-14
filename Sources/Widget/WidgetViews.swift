import SwiftUI

struct SignalWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SignalEntry

    var body: some View {
        if let summary = entry.summary {
            switch family {
            case .systemSmall: SmallSignalView(summary: summary)
            case .systemMedium: MediumSignalView(summary: summary)
            case .systemLarge: LargeSignalView(summary: summary)
            default: SmallSignalView(summary: summary)
            }
        } else {
            NoDataView()
        }
    }
}

struct NoDataView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "wifi.slash")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("No data yet")
                .font(.callout)
            Text("Open WiFi Signal Monitor to start recording.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private func rssiText(_ rssi: Int?) -> String {
    guard let r = rssi, r < 0 else { return "—" }
    return "\(r) dBm"
}

private func nameText(_ summary: WidgetSummary) -> String {
    if let n = summary.current.ssid, !n.isEmpty { return n }
    return summary.current.connected ? "Unknown network" : "Not connected"
}

struct SmallSignalView: View {
    let summary: WidgetSummary
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 6) {
                SignalBarsView(rssi: summary.current.rssi, size: 12)
                Text("Wi-Fi").font(.caption).foregroundStyle(.secondary)
            }
            Text(rssiText(summary.current.rssi))
                .font(.system(size: 30, weight: .semibold, design: .rounded).monospacedDigit())
            Text(nameText(summary))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct MediumSignalView: View {
    let summary: WidgetSummary

    private var last24h: [SeriesPoint] {
        let cutoff = Date().timeIntervalSince1970 - 86_400
        return summary.series.filter { $0.t >= cutoff }
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    SignalBarsView(rssi: summary.current.rssi, size: 12)
                    Text("Wi-Fi").font(.caption).foregroundStyle(.secondary)
                }
                Text(rssiText(summary.current.rssi))
                    .font(.system(size: 26, weight: .semibold, design: .rounded).monospacedDigit())
                Text(nameText(summary))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text("7d avg \(summary.stats.avg.map { "\($0)" } ?? "—") dBm")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if !last24h.isEmpty {
                RssiChartView(series: last24h, color: .cyan, xLabels: .hour,
                              timeRange: Date().addingTimeInterval(-86_400) ... Date())
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct LargeSignalView: View {
    let summary: WidgetSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        SignalBarsView(rssi: summary.current.rssi, size: 14)
                        Text("Wi-Fi Signal").font(.headline)
                    }
                    Text(rssiText(summary.current.rssi))
                        .font(.system(size: 34, weight: .semibold, design: .rounded).monospacedDigit())
                    Text(nameText(summary))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    statRow("Min", summary.stats.min)
                    statRow("Avg", summary.stats.avg)
                    statRow("Max", summary.stats.max)
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            if !summary.series.isEmpty {
                RssiChartView(series: summary.series, color: .cyan, xLabels: .weekday,
                              timeRange: Date().addingTimeInterval(-7 * 86_400) ... Date())
                    .frame(minHeight: 90)
            }
            Text(updatedText)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func statRow(_ label: String, _ value: Int?) -> some View {
        HStack(spacing: 4) {
            Text(label)
            Spacer()
            Text(value.map(String.init) ?? "—")
        }
        .frame(width: 64)
    }

    private var updatedText: String {
        let d = Date(timeIntervalSince1970: summary.updated)
        return "Updated \(d.formatted(date: .omitted, time: .shortened)) · last 7 days"
    }
}


