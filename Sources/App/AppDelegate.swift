import AppKit
import Darwin
import os
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var model: AppModel!
    private var sampler: Sampler!
    private let log = Logger(subsystem: "com.wifisignal.monitor", category: "app")

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory) // menu-bar app: no Dock icon
        Paths.ensureDirectories()

        // Single instance: the LaunchAgent may already have started a copy.
        guard InstanceLock.claim() else {
            log.info("another instance is already running; quitting")
            NSApp.terminate(nil)
            return
        }

        UserDefaults.standard.register(defaults: [
            "samplingInterval": 5,
            "showDBmInMenuBar": false,
            "showNetworkName": false,
            "launchAtLogin": true,
            "launchAtLoginInitialized": false,
        ])

        if !UserDefaults.standard.bool(forKey: "launchAtLoginInitialized") {
            UserDefaults.standard.set(true, forKey: "launchAtLoginInitialized")
            UserDefaults.standard.set(true, forKey: "launchAtLogin")
            if (try? LaunchAtLogin.install()) != nil {
                log.info("LaunchAgent installed on first run")
            }
        }

        
        model = AppModel()
        setupStatusItem()
        setupPopover()
        sampler = Sampler(model: model)
        sampler.start()

        NotificationCenter.default.addObserver(self,
                                               selector: #selector(settingsChanged),
                                               name: .settingsChanged,
                                               object: nil)
        log.info("WiFi Signal Monitor started (sampling every \(Settings.samplingInterval)s)")
    }

    func applicationWillTerminate(_ notification: Notification) {
        sampler?.stop()
        InstanceLock.release()
    }

    // MARK: - Status item

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = SignalIcon.image(rssi: model.current.rssi, connected: model.current.connected)
        item.button?.target = self
        item.button?.action = #selector(togglePopover)
        item.button?.toolTip = "WiFi Signal Monitor"
        statusItem = item
        updateTitle()

        NotificationCenter.default.addObserver(self,
                                               selector: #selector(signalUpdated),
                                               name: .signalUpdated,
                                               object: nil)
    }

    @objc private func signalUpdated(_ notification: Notification) {
        guard let button = statusItem?.button else { return }
        button.image = SignalIcon.image(rssi: model.current.rssi, connected: model.current.connected)
        updateTitle()
    }

    @objc private func settingsChanged(_ notification: Notification) {
        updateTitle()
    }

    private func updateTitle() {
        guard let button = statusItem?.button else { return }
        let show = UserDefaults.standard.bool(forKey: "showDBmInMenuBar")
        if show, let r = model.current.rssi, r < 0 {
            button.title = "\(r)"
        } else {
            button.title = ""
        }
    }

    // MARK: - Popover

    private func setupPopover() {
        let p = NSPopover()
        p.behavior = .transient
        p.contentSize = NSSize(width: 380, height: 520)
        p.contentViewController = NSHostingController(rootView: PopoverView().environmentObject(model))
        popover = p
    }

    @objc private func togglePopover() {
        guard let button = statusItem?.button, let p = popover else { return }
        if p.isShown {
            p.performClose(nil)
        } else {
            model.refreshFromDisk()
            p.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate()
            NotificationCenter.default.post(name: .popoverOpened, object: nil)
        }
    }
}
