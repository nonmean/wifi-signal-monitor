import Foundation

// MARK: - Core models

/// One recorded Wi-Fi signal sample.
struct SignalSample: Codable, Equatable {
    var t: TimeInterval          // epoch seconds
    var ssid: String?
    var rssi: Int?               // dBm, negative
    var noise: Int?              // dBm, negative
    var channel: Int?
    var txRate: Double?          // Mbps
    var connected: Bool
}

/// Current state of the Wi-Fi interface.
struct NetworkSnapshot: Equatable {
    var interfaceName: String?
    var ssid: String?
    var rssi: Int?
    var noise: Int?
    var channel: Int?
    var txRate: Double?
    var connected: Bool
    var sampledAt: TimeInterval

    init(interfaceName: String? = nil, ssid: String? = nil, rssi: Int? = nil,
         noise: Int? = nil, channel: Int? = nil, txRate: Double? = nil,
         connected: Bool = false, sampledAt: TimeInterval = Date().timeIntervalSince1970) {
        self.interfaceName = interfaceName
        self.ssid = ssid
        self.rssi = rssi
        self.noise = noise
        self.channel = channel
        self.txRate = txRate
        self.connected = connected
        self.sampledAt = sampledAt
    }
}

/// A point in an aggregated time series used by charts.
struct SeriesPoint: Codable, Hashable {
    var t: TimeInterval
    var rssi: Int
}

struct SignalStats: Codable, Hashable {
    var min: Int?
    var max: Int?
    var avg: Int?
    var count: Int

    static let empty = SignalStats(min: nil, max: nil, avg: nil, count: 0)
}

/// Compact JSON payload the app writes and the widget reads.
struct WidgetSummary: Codable {
    var updated: TimeInterval
    var current: Current
    var series: [SeriesPoint]
    var stats: SignalStats

    struct Current: Codable {
        var ssid: String?
        var rssi: Int?
        var noise: Int?
        var channel: Int?
        var txRate: Double?
        var connected: Bool
        var sampledAt: TimeInterval
    }
}

// MARK: - Signal quality

enum SignalQuality {
    case disconnected, poor, fair, good, excellent

    static func quality(for rssi: Int?) -> SignalQuality {
        guard let r = rssi, r < 0 else { return .disconnected }
        switch r {
        case ..<(-85): return .poor
        case ..<(-72): return .fair
        case ..<(-55): return .good
        default: return .excellent
        }
    }

    var label: String {
        switch self {
        case .disconnected: return "Disconnected"
        case .poor: return "Poor"
        case .fair: return "Fair"
        case .good: return "Good"
        case .excellent: return "Excellent"
        }
    }
}

// MARK: - Formatting helpers

func formatRSSI(_ rssi: Int?) -> String {
    guard let r = rssi, r < 0 else { return "—" }
    return "\(r) dBm"
}

func intervalLabel(_ seconds: Int) -> String {
    if seconds >= 60 { return "\(seconds / 60) min" }
    return "\(seconds) s"
}

func formatRate(_ rate: Double?) -> String {
    guard let r = rate, r > 0 else { return "—" }
    if r >= 1000 { return String(format: "%.1f Gb/s", r / 1000) }
    return "\(Int(r.rounded())) Mb/s"
}

// MARK: - Date helpers

extension Date {
    /// Local calendar day key, e.g. "2026-05-20".
    var dayKey: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = .current
        return f.string(from: self)
    }
}
