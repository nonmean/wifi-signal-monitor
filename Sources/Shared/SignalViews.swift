import Charts
import SwiftUI

enum XLabelStyle {
    case weekday, hour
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

/// Line + area chart of an RSSI time series.
struct RssiChartView: View {
    var series: [SeriesPoint]
    var color: Color = .blue
    var xLabels: XLabelStyle = .weekday

    private var domain: ClosedRange<Double> {
        guard !series.isEmpty else { return -100 ... -20 }
        let vals = series.map(\.rssi)
        let mn = vals.min() ?? -100
        let mx = vals.max() ?? -20
        let lo = max(-110, ((mn - 6) / 5) * 5)
        let hi = min(-10, ((mx + 10) / 5) * 5)
        return Double(lo) ... Double(hi)
    }

    var body: some View {
        Chart(series, id: \.t) { p in
            AreaMark(
                x: .value("Time", Date(timeIntervalSince1970: p.t)),
                y: .value("RSSI", p.rssi)
            )
            .interpolationMethod(.monotone)
            .foregroundStyle(LinearGradient(colors: [color.opacity(0.35), color.opacity(0.02)],
                                            startPoint: .top, endPoint: .bottom))
            LineMark(
                x: .value("Time", Date(timeIntervalSince1970: p.t)),
                y: .value("RSSI", p.rssi)
            )
            .interpolationMethod(.monotone)
            .foregroundStyle(color)
            .lineStyle(StrokeStyle(lineWidth: 1.6))
        }
        .chartYScale(domain: domain)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(.quaternary)
                AxisValueLabel(format: xLabels == .weekday
                               ? .dateTime.weekday(.abbreviated)
                               : .dateTime.hour(.defaultDigits(amPM: .omitted)))
                    .font(.caption2)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine().foregroundStyle(.quaternary)
                AxisValueLabel().font(.caption2)
            }
        }
    }
}
