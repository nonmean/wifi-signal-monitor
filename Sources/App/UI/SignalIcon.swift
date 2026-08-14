import AppKit

/// Menu bar icon: a 4-bar signal strength glyph colored by quality.
enum SignalIcon {
    static func image(rssi: Int?, connected: Bool) -> NSImage {
        let size = NSSize(width: 19, height: 17)
        let image = NSImage(size: size)
        image.lockFocus()
        defer { image.unlockFocus() }

        let quality = SignalQuality.quality(for: rssi)
        let activeBars: Int
        switch quality {
        case .disconnected: activeBars = 0
        case .poor: activeBars = 1
        case .fair: activeBars = 2
        case .good: activeBars = 3
        case .excellent: activeBars = 4
        }

        let barWidth: CGFloat = 2.4
        let gap: CGFloat = 1.8
        let totalWidth = barWidth * 4 + gap * 3
        let x0 = (size.width - totalWidth) / 2
        let heights: [CGFloat] = [4, 7, 10, 13]
        let scale = size.height / 16

        let activeColor = connected ? color(for: quality) : NSColor.systemGray
        for i in 0..<4 {
            let h = heights[i] * scale
            let rect = NSRect(x: x0 + CGFloat(i) * (barWidth + gap),
                              y: 1.0,
                              width: barWidth,
                              height: h)
            let path = NSBezierPath(roundedRect: rect, xRadius: 0.8, yRadius: 0.8)
            if i < activeBars {
                activeColor.setFill()
            } else {
                NSColor.labelColor.withAlphaComponent(0.22).setFill()
            }
            path.fill()
        }
        return image
    }

    private static func color(for q: SignalQuality) -> NSColor {
        switch q {
        case .disconnected: return .systemGray
        case .poor: return .systemRed
        case .fair: return .systemOrange
        case .good: return .systemYellow
        case .excellent: return .systemGreen
        }
    }
}
