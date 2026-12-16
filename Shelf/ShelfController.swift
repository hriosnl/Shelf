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

final class ShelfController: NSObject {
    weak var delegate: ShelfControllerDelegate?

    private(set) var items: [ShelfItem] = []
    private let panel: ShelfPanel
    private let shelfViewController: ShelfViewController
    private var escapeMonitor: Any?

    private let now: () -> ContinuousClock.Instant
    private var deadline: ContinuousClock.Instant?
    private var expiration: Task<Void, Never>?
    private var activeTransfers = 0
    var autoClearEnabled = ShelfSettings.autoClear {
        didSet {
            ShelfSettings.autoClear = autoClearEnabled
            if autoClearEnabled {
                startExpiration()
            } else {
                cancelExpiration()
            }
        }
    }

    init(now: @escaping () -> ContinuousClock.Instant = { .now }) {
        self.now = now
        shelfViewController = ShelfViewController()
        panel = ShelfPanel(contentViewController: shelfViewController)
        super.init()
        shelfViewController.controller = self
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(checkExpiration), name: NSWorkspace.didWakeNotification, object: nil
        )
    }

    func beginShare() -> NSSharingServicePicker? {
        guard !items.isEmpty else { return nil }
        beginTransfer()
        let picker = NSSharingServicePicker(items: items.map(\.url))
        picker.delegate = self
        return picker
    }

    var panelFrame: NSRect {
        panel.frame
    }

    var isPanelVisible: Bool {
        panel.isVisible && panel.alphaValue > 0
    }

    func toggleNearCursor() {
        if isPanelVisible {
            hide()
        } else {
            showNearCursor()
        }
    }

    func showNearCursor() {
        cancelExpiration()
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
        guard isPanelVisible else { return }
        panel.orderOut(nil)
        removeEscapeMonitor()
        startExpiration()
    }

    private func cancelExpiration() {
        expiration?.cancel()
        expiration = nil
        deadline = nil
    }

    func beginTransfer() {
        activeTransfers += 1
        cancelExpiration()
    }

    func endTransfer() {
        activeTransfers -= 1
        startExpiration()
    }

    private var canExpire: Bool {
        autoClearEnabled && activeTransfers == 0 && !items.isEmpty && !isPanelVisible
    }

    private func startExpiration() {
        guard canExpire else { return }
        deadline = now() + .seconds(120)
        checkExpiration()
    }

    @objc private func checkExpiration(_ notification: Notification? = nil) {
        guard let deadline else { return }
        expiration?.cancel()
        guard canExpire else { return cancelExpiration() }
        if now() >= deadline {
            clear()
            return
        }
        expiration = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(until: deadline, clock: .continuous)
                self?.checkExpiration()
            } catch { /* Countdown cancelled. */ }
        }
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
        beginTransfer()
        return ShelfDrag(items: items, mode: ShelfSettings.transferMode)
    }

    func finishDrag(_ drag: ShelfDrag, operation: NSDragOperation) {
        defer { endTransfer() }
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
        if items.isEmpty { cancelExpiration() }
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

extension ShelfController: NSSharingServicePickerDelegate, NSSharingServiceDelegate {
    func sharingServicePicker(_ picker: NSSharingServicePicker, delegateFor service: NSSharingService) -> NSSharingServiceDelegate? {
        self
    }

    func sharingServicePicker(_ picker: NSSharingServicePicker, didChoose service: NSSharingService?) {
        if service == nil { endTransfer() }
    }

    func sharingService(_ service: NSSharingService, didShareItems items: [Any]) {
        endTransfer()
    }

    func sharingService(_ service: NSSharingService, didFailToShareItems items: [Any], error: Error) {
        endTransfer()
    }
}
