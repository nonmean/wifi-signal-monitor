import AppKit
import SwiftUI
import Charts

@main
struct MockPopoverMain {
    static func main() {
        var week: [SeriesPoint] = []
        let now = Date().timeIntervalSince1970
        let start = now - 7 * 86_400
        for i in 0..<336 {
            week.append(SeriesPoint(t: start + Double(i) * 1800,
                                    rssi: -55 + Int(12.0 * sin(Double(i) / 14.0))))
        }

        let view = VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("UPC6073411").font(.headline)
                Spacer()
                Text("-22 dBm").font(.title3).bold()
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Range picker + stats").font(.caption)
                RssiChartView(series: week, color: .blue, xLabels: .weekday,
                              timeRange: Date().addingTimeInterval(-7 * 86_400) ... Date())
                    .frame(height: 150)
            }
            Divider()
            Text("Settings section").font(.caption)
        }
        .padding(16)
        .frame(width: 380)
        .background(Color.white)

        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        guard let img = renderer.nsImage, let tiff = img.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: NSBitmapImageRep.FileType.png, properties: [:]) else { print("fail"); return }
        try? png.write(to: URL(fileURLWithPath: ".tmp/mock-popover.png"))
        print("wrote mock-popover.png \(rep.pixelsWide)x\(rep.pixelsHigh)")
    }
}
