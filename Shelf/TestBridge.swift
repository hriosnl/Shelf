import AppKit
import Foundation

enum ShelfTestCommand: String {
    case toggle
    case show
    case hide
    case clear
    case add
    case remove
    case setMode
    case status
}

final class TestBridge {
    static let supportDirectory: URL = {
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Shelf", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static let commandURL = supportDirectory.appendingPathComponent("command.json")
    static let statusURL = supportDirectory.appendingPathComponent("status.json")

    private weak var controller: ShelfController?
    private var isPolling = false

    init(controller: ShelfController) {
        self.controller = controller
        startPollingCommands()
    }

    private func startPollingCommands() {
        if !FileManager.default.fileExists(atPath: Self.commandURL.path) {
            FileManager.default.createFile(atPath: Self.commandURL.path, contents: Data())
        }
        schedulePoll()
    }

    private func schedulePoll() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self else { return }
            self.consumeCommandFile()
            self.schedulePoll()
        }
    }

    private func consumeCommandFile() {
        guard let controller else { return }
        guard let data = try? Data(contentsOf: Self.commandURL), !data.isEmpty else { return }
        guard
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let actionRaw = object["action"] as? String,
            let action = ShelfTestCommand(rawValue: actionRaw)
        else {
            return
        }

        switch action {
        case .toggle:
            controller.toggleNearCursor()
        case .show:
            controller.showNearCursor()
        case .hide:
            controller.hide()
        case .clear:
            controller.clear()
        case .add:
            let paths = object["paths"] as? [String] ?? []
            let urls = paths.map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath) }
            controller.add(urls: urls)
        case .remove:
            let paths = Set((object["paths"] as? [String] ?? []).map { ($0 as NSString).expandingTildeInPath })
            let items = controller.items.filter { paths.contains($0.url.path) }
            controller.remove(items: items)
        case .setMode:
            if let modeRaw = object["mode"] as? String, let mode = TransferMode(rawValue: modeRaw) {
                ShelfSettings.transferMode = mode
            }
        case .status:
            writeStatus(for: controller)
        }

        writeStatus(for: controller)

        try? Data().write(to: Self.commandURL)
    }

    private func writeStatus(for controller: ShelfController) {
        let payload: [String: Any] = [
            "panelVisible": controller.isPanelVisible,
            "panelFrame": "\(controller.panelFrame)",
            "transferMode": ShelfSettings.transferMode.rawValue,
            "itemCount": controller.items.count,
            "items": controller.items.map { [
                "name": $0.displayName,
                "path": $0.url.path,
                "isDirectory": $0.isDirectory,
                "isTemporary": $0.isTemporary
            ] },
            "timestamp": ISO8601DateFormatter().string(from: Date())
        ]

        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted]) else {
            return
        }

        try? data.write(to: Self.statusURL, options: .atomic)
    }
}