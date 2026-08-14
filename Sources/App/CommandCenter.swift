import Darwin
import Foundation

/// Watches `Paths.commandDir` for command files written by the CLI and
/// dispatches them to the app delegate on the main thread.
final class CommandCenter {
    private weak var appDelegate: AppDelegate?
    private let dir: URL
    private var source: DispatchSourceFileSystemObject?
    private let queue = DispatchQueue(label: "com.wifisignal.monitor.commands", qos: .utility)

    init(appDelegate: AppDelegate) {
        self.appDelegate = appDelegate
        self.dir = Paths.commandDir
    }

    func start() {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        process() // handle anything left over from a previous run
        let fd = open(dir.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd,
                                                            eventMask: [.write, .delete, .rename],
                                                            queue: queue)
        src.setEventHandler { [weak self] in self?.process() }
        src.setCancelHandler { close(fd) }
        src.resume()
        source = src
    }

    private func process() {
        guard let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return }
        var lastAction: String?
        for f in files where f.pathExtension == "json" {
            guard let data = try? Data(contentsOf: f),
                  let cmd = try? JSONDecoder().decode(Command.self, from: data) else { continue }
            DispatchQueue.main.async { [weak self] in
                self?.appDelegate?.handle(command: cmd)
            }
            try? FileManager.default.removeItem(at: f)
            lastAction = cmd.action
        }
        if let action = lastAction {
            let status = CommandStatus(lastAction: action, ts: Date().timeIntervalSince1970)
            if let data = try? JSONEncoder().encode(status) {
                try? data.write(to: Paths.statusFile, options: .atomic)
            }
        }
    }
}
