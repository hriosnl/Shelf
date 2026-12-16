import AppKit

final class TestBridge {
    private weak var controller: ShelfController?
    private let mailbox: ShelfMailbox

    init?(controller: ShelfController) {
        guard let mailbox = try? ShelfMailbox() else { return nil }
        self.mailbox = mailbox
        self.controller = controller
        schedulePoll()
    }

    private func schedulePoll() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self, let controller = self.controller else { return }
            do {
                try self.mailbox.receive { try self.perform($0, on: controller) }
            } catch {
                NSLog("Shelf automation failed: %@", error.localizedDescription)
            }
            self.schedulePoll()
        }
    }

    private func perform(_ action: ShelfCommand, on controller: ShelfController) throws -> Data {
        switch action {
        case .toggle: controller.toggleNearCursor()
        case .show: controller.showNearCursor()
        case .hide: controller.hide()
        case .clear: controller.clear()
        case .add(let paths):
            controller.add(urls: paths.map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath) })
        case .remove(let paths):
            let paths = Set(paths.map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath).standardizedFileURL.path })
            controller.remove(items: controller.items.filter { paths.contains($0.url.path) })
        case .setMode(let mode): ShelfSettings.transferMode = mode
        case .status: return try status(for: controller)
        }
        return Data("ok".utf8)
    }

    private func status(for controller: ShelfController) throws -> Data {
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

        return try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted])
    }
}
