import AppKit
import SwiftUI

@main
struct MeasureMain {
    static func main() {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("wsm-measure-\(UUID().uuidString)", isDirectory: true)
        let model = AppModel(store: HistoryStore(dir: tmp.appendingPathComponent("hist", isDirectory: true)))
        let view = PopoverView().environmentObject(model)

        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        guard let img = renderer.nsImage, let tiff = img.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { print("fail"); return }
        print("NATURAL: \(rep.pixelsWide / 2) x \(rep.pixelsHigh / 2) pt")

        // also measure with data present (non-empty chart)
        try? png(rep).write(to: URL(fileURLWithPath: ".tmp/measure.png"))
        print("wrote .tmp/measure.png")
    }

    static func png(_ rep: NSBitmapImageRep) -> Data {
        rep.representation(using: NSBitmapImageRep.FileType.png, properties: [:])!
    }
}
