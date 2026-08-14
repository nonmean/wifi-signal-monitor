import AppKit
import SwiftUI

/// A small floating window showing the same content as the former menu-bar
/// popover. Shown on demand (CLI `--show`); closing it does not stop the
/// background sampling.
final class MainWindowController: NSObject, NSWindowDelegate {
    private let model: AppModel
    private var window: NSWindow?

    init(model: AppModel) {
        self.model = model
        super.init()
    }

    func show() {
        if window == nil {
            let host = NSHostingController(rootView: PopoverView().environmentObject(model))
            let w = NSWindow(contentViewController: host)
            w.title = "WiFi Signal Monitor"
            w.styleMask = [.titled, .closable, .miniaturizable]
            w.setContentSize(NSSize(width: 384, height: 560))
            w.isReleasedWhenClosed = false
            w.delegate = self
            if let screen = NSScreen.main {
                let f = screen.visibleFrame
                w.setFrameOrigin(NSPoint(x: f.maxX - w.frame.width - 24,
                                         y: f.maxY - w.frame.height - 40))
            }
            window = w
        }
        model.refreshFromDisk()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
        NotificationCenter.default.post(name: .popoverOpened, object: nil)
    }

    func windowWillClose(_ notification: Notification) {
        // Keep running in the background — the widget still needs data.
    }
}
