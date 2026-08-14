import Foundation

/// A command sent from the CLI (or tests) to the running app via a JSON file.
struct Command: Codable {
    let action: String
    var enabled: Bool?
    var ts: Double

    init(action: String, enabled: Bool? = nil, ts: Double = Date().timeIntervalSince1970) {
        self.action = action
        self.enabled = enabled
        self.ts = ts
    }
}

struct CommandStatus: Codable {
    var lastAction: String
    var ts: Double
}
