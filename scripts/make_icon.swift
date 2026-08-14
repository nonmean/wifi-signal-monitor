import AppKit

// Usage: swift make_icon.swift <output-dir>
// Renders a simple Wi-Fi glyph icon into <output-dir>/AppIcon.iconset/*.png.
let args = CommandLine.arguments
guard args.count > 1 else {
    FileHandle.standardError.write(Data("usage: swift make_icon.swift <output-dir>\n".utf8))
    exit(2)
}
let outDir = URL(fileURLWithPath: args[1], isDirectory: true)
let iconset = outDir.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func drawIcon(pixels: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: pixels, height: pixels))
    image.lockFocus()
    defer { image.unlockFocus() }

    let rect = NSRect(x: 0, y: 0, width: pixels, height: pixels)
    let gradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.10, green: 0.42, blue: 0.95, alpha: 1),
        NSColor(calibratedRed: 0.04, green: 0.12, blue: 0.52, alpha: 1),
    ])!
    gradient.draw(in: NSBezierPath(roundedRect: rect, xRadius: pixels * 0.185, yRadius: pixels * 0.185), angle: -90)

    let s = pixels / 1024.0
    let center = NSPoint(x: 512 * s, y: 440 * s)

    NSColor.white.setFill()
    let dot = NSBezierPath(ovalIn: NSRect(x: center.x - 58 * s, y: center.y - 58 * s,
                                          width: 116 * s, height: 116 * s))
    dot.fill()

    NSColor.white.setStroke()
    for radius in [200.0, 320.0, 440.0] {
        let path = NSBezierPath()
        path.lineWidth = 44 * s
        path.lineCapStyle = .round
        path.appendArc(withCenter: center, radius: radius * s, startAngle: 35, endAngle: 145)
        path.stroke()
    }
    return image
}

let specs: [(name: String, pixels: CGFloat)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]
for spec in specs {
    let img = drawIcon(pixels: spec.pixels)
    guard let tiff = img.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        continue
    }
    try? png.write(to: iconset.appendingPathComponent(spec.name))
}
print("icon written to \(iconset.path)")
