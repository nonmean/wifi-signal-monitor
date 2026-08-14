import AppKit
import Darwin
import os
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var model: AppModel!
    private var sampler: Sampler!
    private var commandCenter: CommandCenter!
    private var windowController: MainWindowController!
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
            "menuBarEnabled": true, // menu bar (top bar) icon on by default
        ])

        if !UserDefaults.standard.bool(forKey: "launchAtLoginInitialized") {
            UserDefaults.standard.set(true, forKey: "launchAtLoginInitialized")
            UserDefaults.standard.set(true, forKey: "launchAtLogin")
            if (try? LaunchAtLogin.install()) != nil {
                log.info("LaunchAgent installed on first run")
            }
        } else {
            LaunchAtLogin.updatePathIfNeeded() // re-point if the app moved
        }

        
        model = AppModel()
        if UserDefaults.standard.bool(forKey: "menuBarEnabled") {
            setupStatusItem()
        }
        setupPopover()
        windowController = MainWindowController(model: model)
        sampler = Sampler(model: model)
        sampler.start()

        commandCenter = CommandCenter(appDelegate: self)
        commandCenter.start()

        NotificationCenter.default.addObserver(self,
                                               selector: #selector(settingsChanged),
                                               name: .settingsChanged,
                                               object: nil)
        if AppFlags.openWindow {
            DispatchQueue.main.async { self.showMainWindow() }
        }
        log.info("started \(UserDefaults.standard.bool(forKey: "menuBarEnabled") ? "(menu bar mode)" : "(headless mode)"); sampling every \(Settings.samplingInterval)s")
    }

    func applicationWillTerminate(_ notification: Notification) {
        sampler?.stop()
        InstanceLock.release()
    }

    // MARK: - Commands (from CLI) and main window

    func handle(command: Command) {
        switch command.action {
        case "showWindow":
            log.info("command: show window")
            showMainWindow()
        case "quit":
            log.info("command: quit")
            NSApp.terminate(nil)
        case "menuBar":
            UserDefaults.standard.set(command.enabled ?? false, forKey: "menuBarEnabled")
            rebuildStatusItem()
        default:
            log.warning("unknown command: \(command.action)")
        }
    }

    func showMainWindow() {
        windowController.show()
    }

    private func rebuildStatusItem() {
        if UserDefaults.standard.bool(forKey: "menuBarEnabled") {
            if statusItem == nil { setupStatusItem() }
        } else if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
    }

    // MARK: - Status item

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = SignalIcon.image(rssi: model.current.rssi, connected: model.current.connected)
        item.button?.imagePosition = .imageLeft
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
        let newTitle: String
        if show, let r = model.current.rssi, r < 0 {
            newTitle = "\(r)"
        } else {
            newTitle = ""
        }
        guard button.title != newTitle else { return }
        button.title = newTitle
        // Re-anchor an open popover so it stays under the (possibly resized)
        // menu-bar item instead of leaving a stray arrow/offset.
        if let p = popover, p.isShown {
            p.performClose(nil)
            p.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }

    // MARK: - Popover

    private func setupPopover() {
        let p = NSPopover()
        p.behavior = .transient
        p.contentSize = NSSize(width: 380, height: 460)
        p.contentViewController = NSHostingController(rootView: PopoverView().environmentObject(model))
        p.delegate = self
        popover = p
    }

    func popoverDidClose(_ notification: Notification) {
        updateTitle()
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
