import AppKit
import Combine
import Foundation

final class AppModel: ObservableObject {
    @Published var current: NetworkSnapshot
    @Published var lastUpdated: Date?
    @Published var historyCount: Int = 0

    let store: HistoryStore

    init(store: HistoryStore = HistoryStore()) {
        self.store = store
        self.current = store.loadCurrentSnapshot() ?? NetworkSnapshot(connected: false)
        self.lastUpdated = Date()
    }

    func update(_ snap: NetworkSnapshot) {
        current = snap
        lastUpdated = Date()
        historyCount = store.dayFileCount
        NotificationCenter.default.post(name: .signalUpdated, object: snap)
    }

    func refreshFromDisk() {
        if let c = store.loadCurrentSnapshot() {
            current = c
            lastUpdated = Date()
        }
        historyCount = store.dayFileCount
    }
}

extension Notification.Name {
    static let signalUpdated = Notification.Name("com.wifisignal.monitor.signalUpdated")
    static let popoverOpened = Notification.Name("com.wifisignal.monitor.popoverOpened")
    static let settingsChanged = Notification.Name("com.wifisignal.monitor.settingsChanged")
    static let refreshRequested = Notification.Name("com.wifisignal.monitor.refreshRequested")
}
