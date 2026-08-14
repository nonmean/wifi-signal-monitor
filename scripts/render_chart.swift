import AppKit
import SwiftUI

@main
struct RenderChartMain {
    static func main() {
        let outDir = URL(fileURLWithPath: ".tmp", isDirectory: true)
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        // Realistic 7-day series (30-min buckets)
        var week: [SeriesPoint] = []
        let now = Date().timeIntervalSince1970
        let start = now - 7 * 86_400
        for i in 0..<336 {
            let t = start + Double(i) * 1800
            let base = -55.0 + 12.0 * sin(Double(i) / 14.0)
            let spike = (i % 97 == 0) ? 18.0 : 0.0
            week.append(SeriesPoint(t: t, rssi: Int(base - spike)))
        }

        // 24-hour series (60-s buckets)
        var day: [SeriesPoint] = []
        let dayStart = now - 86_400
        for i in 0..<120 {
            let t = dayStart + Double(i) * 720
            day.append(SeriesPoint(t: t, rssi: -52 + Int(10.0 * sin(Double(i) / 8.0))))
        }

        // Strong-signal edge case
        var strong: [SeriesPoint] = []
        for i in 0..<336 {
            strong.append(SeriesPoint(t: start + Double(i) * 1800, rssi: -18 - (i % 4)))
        }

        // Short data (13h) in a full 24h window — mimics a fresh install
        var short: [SeriesPoint] = []
        let sStart = now - 13 * 3600
        for i in 0..<130 {
            short.append(SeriesPoint(t: sStart + Double(i) * 360, rssi: -45 + Int(8.0 * sin(Double(i) / 12.0))))
        }

        // 4-week series (2h buckets)
        var month: [SeriesPoint] = []
        let mStart = now - 28 * 86_400
        for i in 0..<336 {
            month.append(SeriesPoint(t: mStart + Double(i) * 7200, rssi: -50 + Int(14.0 * sin(Double(i) / 20.0))))
        }

        // Weak-signal edge case
        var weak: [SeriesPoint] = []
        for i in 0..<336 {
            weak.append(SeriesPoint(t: start + Double(i) * 1800, rssi: -92 - (i % 4)))
        }

        func render(_ view: some View, _ name: String, width: CGFloat, height: CGFloat) {
            let hosted = view.frame(width: width, height: height)
                .padding(10)
                .background(Color.white)
            let renderer = ImageRenderer(content: hosted)
            renderer.scale = 2
            guard let img = renderer.nsImage,
                  let tiff = img.tiffRepresentation,
                  let rep = NSBitmapImageRep(data: tiff),
                  let png = rep.representation(using: .png, properties: [:]) else {
                print("render failed: \(name)")
                return
            }
            let url = outDir.appendingPathComponent(name)
            try? png.write(to: url)
            print("wrote \(name)")
        }

        render(RssiChartView(series: week, color: .blue, xLabels: .weekday), "chart-week.png", width: 380, height: 150)
        render(RssiChartView(series: day, color: .blue, xLabels: .hour), "chart-day.png", width: 380, height: 150)
        render(RssiChartView(series: week, color: .cyan, xLabels: .weekday), "chart-widget.png", width: 330, height: 170)
        render(RssiChartView(series: strong, color: .blue, xLabels: .weekday), "chart-strong.png", width: 380, height: 150)
        render(RssiChartView(series: weak, color: .blue, xLabels: .weekday), "chart-weak.png", width: 380, height: 150)
        render(RssiChartView(series: month, color: .blue, xLabels: .monthDay), "chart-month.png", width: 380, height: 150)
        render(RssiChartView(series: short, color: .blue, xLabels: .hour,
                             timeRange: Date().addingTimeInterval(-86_400) ... Date()), "chart-short.png", width: 380, height: 150)
    }
}
