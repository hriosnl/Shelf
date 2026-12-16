import AppKit

struct ShelfDrag {
    fileprivate let items: [ShelfItem]
    fileprivate let mode: TransferMode

    var urls: [URL] { items.map(\.url) }
    var allowedOperations: NSDragOperation { mode == .move ? [.move, .copy] : .copy }
}

protocol ShelfControllerDelegate: AnyObject {
    func shelfItemsDidChange()
}

final class ShelfController {
    weak var delegate: ShelfControllerDelegate?

    private(set) var items: [ShelfItem] = []
    private let panel: ShelfPanel
    private let shelfViewController: ShelfViewController
    private var escapeMonitor: Any?

    init() {
        shelfViewController = ShelfViewController()
        panel = ShelfPanel(contentViewController: shelfViewController)
        shelfViewController.controller = self
    }

    var shareAnchorView: NSView {
        shelfViewController.shareAnchorView
    }

    var panelFrame: NSRect {
        panel.frame
    }

    var isPanelVisible: Bool {
        panel.isVisible && panel.alphaValue > 0
    }

    func toggleNearCursor() {
        if isPanelVisible {
            panel.orderOut(nil)
        } else {
            showNearCursor()
        }
    }

    func showNearCursor() {
        if shelfViewController.view.window == nil {
            panel.contentViewController = shelfViewController
        }
        positionNearCursor()
        panel.acceptsMouseMovedEvents = true
        panel.orderFrontRegardless()
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeFirstResponder(shelfViewController)
        installEscapeMonitor()
    }

    func hide() {
        panel.orderOut(nil)
        removeEscapeMonitor()
    }

    private func installEscapeMonitor() {
        guard escapeMonitor == nil else { return }

        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isPanelVisible, event.keyCode == 53 else { return event }
            self.hide()
            return nil
        }
    }

    private func removeEscapeMonitor() {
        if let escapeMonitor {
            NSEvent.removeMonitor(escapeMonitor)
        }
        escapeMonitor = nil
    }

    func add(urls: [URL]) {
        var seen = Set(items.map { $0.url.path })
        var newItems: [ShelfItem] = []
        for url in urls {
            let file = url.standardizedFileURL
            if seen.insert(file.path).inserted {
                newItems.append(ShelfItem(url: file))
            }
        }

        guard !newItems.isEmpty else { return }

        items.append(contentsOf: newItems)
        delegate?.shelfItemsDidChange()
        shelfViewController.reload(items: items)

        if !panel.isVisible {
            showNearCursor()
        }
    }

    func beginDrag() -> ShelfDrag? {
        guard !items.isEmpty else { return nil }
        return ShelfDrag(items: items, mode: ShelfSettings.transferMode)
    }

    func finishDrag(_ drag: ShelfDrag, operation: NSDragOperation) {
        guard drag.mode == .move, operation == .move else { return }
        remove(items: drag.items, hideWhenEmpty: false)
    }

    func remove(item: ShelfItem, hideWhenEmpty: Bool = true) {
        remove(items: [item], hideWhenEmpty: hideWhenEmpty)
    }

    func remove(items removedItems: [ShelfItem], hideWhenEmpty: Bool = true) {
        guard !removedItems.isEmpty else { return }

        let removedIDs = Set(removedItems.map(\.id))
        let stagedURLs = items.compactMap { removedIDs.contains($0.id) ? $0.url : nil }
        TempFileStore.shared.cleanup(stagedURLs)
        items.removeAll { removedIDs.contains($0.id) }
        delegate?.shelfItemsDidChange()
        shelfViewController.reload(items: items)

        if hideWhenEmpty, items.isEmpty, isPanelVisible {
            hide()
        }
    }

    func clear() {
        remove(items: items, hideWhenEmpty: false)
    }

    private func positionNearCursor() {
        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) } ?? NSScreen.main
        let frame = panel.frame
        let screenFrame = screen?.visibleFrame ?? .zero

        var origin = NSPoint(
            x: mouseLocation.x - frame.width * 0.5,
            y: mouseLocation.y + 24
        )

        origin.x = max(screenFrame.minX + 12, min(origin.x, screenFrame.maxX - frame.width - 12))
        origin.y = max(screenFrame.minY + 12, min(origin.y, screenFrame.maxY - frame.height - 12))

        panel.setFrameOrigin(origin)
    }
}
