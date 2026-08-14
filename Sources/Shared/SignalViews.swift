import Charts
import SwiftUI

enum XLabelStyle {
    case weekday, hour, monthDay

    func format(_ date: Date) -> String {
        switch self {
        case .weekday: return date.formatted(.dateTime.weekday(.abbreviated))
        case .hour:
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "HH:00"
            return f.string(from: date)
        case .monthDay: return date.formatted(.dateTime.month(.abbreviated).day())
        }
    }
}

/// 4-bar Wi-Fi signal strength indicator.
struct SignalBarsView: View {
    var rssi: Int?
    var size: CGFloat = 18

    private var quality: SignalQuality { SignalQuality.quality(for: rssi) }

    private var activeBars: Int {
        switch quality {
        case .disconnected: return 0
        case .poor: return 1
        case .fair: return 2
        case .good: return 3
        case .excellent: return 4
        }
    }

    private var color: Color {
        switch quality {
        case .disconnected: return .gray
        case .poor: return .red
        case .fair: return .orange
        case .good: return .yellow
        case .excellent: return .green
        }
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: size * 0.12) {
            ForEach(0..<4, id: \.self) { i in
                RoundedRectangle(cornerRadius: size * 0.12)
                    .fill(i < activeBars ? color : Color.secondary.opacity(0.35))
                    .frame(width: size * 0.18, height: size * (0.25 + 0.21 * CGFloat(i)))
            }
        }
        .frame(height: size)
        .accessibilityLabel("Signal strength: \(quality.label.lowercased())")
    }
}

/// Line + area chart of an RSSI time series with color-coded quality bands
/// and human-readable quality labels ("Poor" ... "Excellent") on the leading
/// axis, next to the numeric dBm axis.
struct RssiChartView: View {
    var series: [SeriesPoint]
    var color: Color = .blue
    var xLabels: XLabelStyle = .weekday
    /// Full time window to display; defaults to the data extent when nil.
    var timeRange: ClosedRange<Date>? = nil

    private var window: ClosedRange<Date> {
        if let tr = timeRange { return tr }
        if let f = series.first?.t, let l = series.last?.t {
            return Date(timeIntervalSince1970: f) ... Date(timeIntervalSince1970: l)
        }
        let now = Date()
        return now.addingTimeInterval(-86_400) ... now
    }

    private struct QualityBand: Identifiable {
        let lo: Double
        let hi: Double
        let mid: Double
        let word: String
        let color: Color
        var id: String { word }
    }

    private static let qualityBands: [QualityBand] = [
        QualityBand(lo: -110, hi: -85, mid: -97.5, word: "Poor", color: .red),
        QualityBand(lo: -85, hi: -72, mid: -78.5, word: "Fair", color: .orange),
        QualityBand(lo: -72, hi: -55, mid: -63.5, word: "Good", color: .yellow),
        QualityBand(lo: -55, hi: -10, mid: -37.5, word: "Excellent", color: .green),
    ]

    /// Centered on the data with padding so the line sits in the middle of
    /// the plot, clamped to the plausible signal range.
    private var domain: ClosedRange<Double> {
        let vals = series.map(\.rssi)
        guard let mn = vals.min(), let mx = vals.max() else { return -110 ... -10 }
        let span = Double(mx - mn)
        let pad = max(span * 0.15, 3) // tight padding so the line fills the plot
        var lo = max(-110, Double(mn) - pad)
        var hi = min(-10, Double(mx) + pad)
        if hi - lo < 8 { // minimum span for a flat line
            let mid = (lo + hi) / 2
            lo = max(-110, mid - 4)
            hi = min(-10, mid + 4)
        }
        return lo ... hi
    }

    private var bandXRange: (start: Double, end: Double) {
        (window.lowerBound.timeIntervalSince1970, window.upperBound.timeIntervalSince1970)
    }

    private var visibleBands: [(lo: Double, hi: Double, mid: Double, word: String, color: Color)] {
        Self.qualityBands.compactMap { band in
            let lo = max(domain.lowerBound, band.lo)
            let hi = min(domain.upperBound, band.hi)
            guard lo < hi else { return nil }
            return (lo, hi, (lo + hi) / 2, band.word, band.color)
        }
    }

    private func word(for value: Double) -> String {
        visibleBands.first { abs($0.mid - value) < 0.5 }?.word ?? ""
    }

    private func bandColor(for value: Double) -> Color {
        visibleBands.first { abs($0.mid - value) < 0.5 }?.color ?? .secondary
    }

    /// Explicit day/hour-aligned ticks so labels are always distinct
    /// (e.g. every 2 days at midnight for the week view) instead of whatever
    /// the automatic tick picker happens to choose.
    private var xTicks: [Date] {
        let cal = Calendar.current
        let first = window.lowerBound
        let last = window.upperBound
        let start: Date
        let step: TimeInterval
        switch xLabels {
        case .hour:
            start = cal.startOfDay(for: first) // round hours: 00, 06, 12, 18
            step = 6 * 3600
        case .weekday:
            start = first // relative to the data start -> 4 labels across 7 days
            step = 2 * 86_400
        case .monthDay:
            start = cal.startOfDay(for: first)
            step = 7 * 86_400
        }
        var ticks: [Date] = []
        var t = start
        while t <= last {
            if t >= first { ticks.append(t) } // only ticks inside the data span
            t = t.addingTimeInterval(step)
        }
        // A 24 h span can contain the same clock hour twice (e.g. two 18:00s a
        // day apart); keep the later one so the axis reads left-to-right.
        var seen = Set<String>()
        var unique: [Date] = []
        for tick in ticks.reversed() {
            let label = xLabels.format(tick)
            if !seen.contains(label) { unique.append(tick); seen.insert(label) }
        }
        ticks = unique.reversed()
        // Keep at most 4, evenly spaced.
        if ticks.count > 4 {
            let n = ticks.count
            let idx = (0..<4).map { min(n - 1, Int((Double($0) / 3.0 * Double(n - 1)).rounded())) }
            ticks = idx.map { ticks[$0] }
        }
        return ticks.isEmpty ? [first] : ticks
    }

    var body: some View {
        let bandX = bandXRange
        Chart {
            ForEach(visibleBands, id: \.word) { vb in
                RectangleMark(
                    xStart: .value("Start", Date(timeIntervalSince1970: bandX.start)),
                    xEnd: .value("End", Date(timeIntervalSince1970: bandX.end)),
                    yStart: .value("Low", vb.lo),
                    yEnd: .value("High", vb.hi)
                )
                .foregroundStyle(vb.color.opacity(0.10))
            }
            ForEach(series, id: \.t) { p in
                LineMark(
                    x: .value("Time", Date(timeIntervalSince1970: p.t)),
                    y: .value("RSSI", p.rssi)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(color)
                .lineStyle(StrokeStyle(lineWidth: 1.6))
            }
        }
        .chartXScale(domain: window)
        .chartYScale(domain: domain)
        .chartXAxis {
            AxisMarks(values: xTicks) { value in
                AxisGridLine().foregroundStyle(Color.gray.opacity(0.25))
                AxisValueLabel {
                    if let d = value.as(Date.self) {
                        Text(xLabels.format(d))
                            .font(.caption2)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine().foregroundStyle(Color.gray.opacity(0.25))
                AxisValueLabel().font(.caption2)
            }
            AxisMarks(position: .leading, values: visibleBands.map { $0.mid }) { value in
                AxisValueLabel {
                    Text(word(for: value.as(Double.self) ?? 0))
                        .font(.system(size: 8, weight: .medium))
                        .foregroundStyle(bandColor(for: value.as(Double.self) ?? 0))
                }
            }
        }
    }
}

