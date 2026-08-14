import Charts
import SwiftUI

enum XLabelStyle {
    case weekday, hour, monthDay

    func format(_ date: Date) -> String {
        switch self {
        case .weekday: return date.formatted(.dateTime.weekday(.abbreviated))
        case .hour: return date.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)))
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
        QualityBand(lo: -55, hi: -20, mid: -37.5, word: "Excellent", color: .green),
    ]

    /// Fixed quality scale: always spans the full Poor...Excellent range so the
    /// bands and word labels are never clipped away, whatever the signal level.
    private var domain: ClosedRange<Double> { -110 ... -20 }

    private var bandXRange: (start: Double, end: Double) {
        guard let first = series.first?.t, let last = series.last?.t, first != last else {
            return (0, 0)
        }
        let pad = max((last - first) / 10, 1800)
        return (first - pad, last + pad)
    }

    private func word(for value: Double) -> String {
        Self.qualityBands.first { abs($0.mid - value) < 0.01 }?.word ?? ""
    }

    private func bandColor(for value: Double) -> Color {
        Self.qualityBands.first { abs($0.mid - value) < 0.01 }?.color ?? .secondary
    }

    var body: some View {
        let bandX = bandXRange
        Chart {
            ForEach(Self.qualityBands) { band in
                RectangleMark(
                    xStart: .value("Start", Date(timeIntervalSince1970: bandX.start)),
                    xEnd: .value("End", Date(timeIntervalSince1970: bandX.end)),
                    yStart: .value("Low", band.lo),
                    yEnd: .value("High", band.hi)
                )
                .foregroundStyle(band.color.opacity(0.10))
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
        .chartYScale(domain: domain)
        .chartXAxis {
            // Content-closure labels (not AxisValueLabel(format:)) — the
            // format-based initializer double-renders labels on Date axes.
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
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
            AxisMarks(position: .leading, values: Self.qualityBands.map { $0.mid }) { value in
                AxisValueLabel {
                    Text(word(for: value.as(Double.self) ?? 0))
                        .font(.system(size: 8, weight: .medium))
                        .foregroundStyle(bandColor(for: value.as(Double.self) ?? 0))
                }
            }
        }
    }
}

