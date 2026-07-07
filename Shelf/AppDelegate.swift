import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let shelfController = ShelfController()
    private let hotkeyManager = HotkeyManager()
    private let shakeDetector = ShakeDetector()
    private var testBridge: TestBridge?
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        testBridge = TestBridge(controller: shelfController)
        configureMenuBar()
        configureTriggers()
        requestInputMonitoringIfNeeded()
    }

    func applicationWillTerminate(_ notification: Notification) {
        shelfController.clear()
        shakeDetector.stop()
    }

    private func configureMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "tray.and.arrow.down.fill", accessibilityDescription: "Shelf")
            button.image?.isTemplate = true
            button.action = #selector(toggleShelfFromMenuBar)
            button.target = self
        }

        let menu = NSMenu()

        let toggleItem = NSMenuItem(title: "Toggle Shelf", action: #selector(toggleShelfFromMenuBar), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)

        let shakeItem = NSMenuItem(title: "Shake to Summon", action: #selector(toggleShake), keyEquivalent: "")
        shakeItem.target = self
        shakeItem.state = shakeDetector.isEnabled ? .on : .off
        shakeItem.tag = 100
        menu.addItem(shakeItem)

        let transferMenu = NSMenu()
        let moveItem = NSMenuItem(title: "Move Items", action: #selector(setTransferModeMove), keyEquivalent: "")
        moveItem.target = self
        moveItem.tag = 200
        transferMenu.addItem(moveItem)

        let copyItem = NSMenuItem(title: "Copy Items", action: #selector(setTransferModeCopy), keyEquivalent: "")
        copyItem.target = self
        copyItem.tag = 201
        transferMenu.addItem(copyItem)

        let transferParent = NSMenuItem(title: "Transfer Mode", action: nil, keyEquivalent: "")
        transferParent.submenu = transferMenu
        menu.addItem(transferParent)
        updateTransferModeMenuState()

        menu.addItem(.separator())

        let clearItem = NSMenuItem(title: "Clear Shelf", action: #selector(clearShelf), keyEquivalent: "")
        clearItem.target = self
        menu.addItem(clearItem)

        let airdropItem = NSMenuItem(title: "Share Shelf…", action: #selector(shareShelf), keyEquivalent: "")
        airdropItem.target = self
        menu.addItem(airdropItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Shelf", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem?.menu = menu
    }

    private func configureTriggers() {
        hotkeyManager.register { [weak self] in
            self?.shelfController.toggleNearCursor()
        }

        shakeDetector.onShake = { [weak self] in
            self?.shelfController.showNearCursor()
        }
        shakeDetector.start()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(transferModeDidChange),
            name: .shelfTransferModeDidChange,
            object: nil
        )
    }

    private func requestInputMonitoringIfNeeded() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    @objc private func toggleShelfFromMenuBar() {
        shelfController.toggleNearCursor()
    }

    @objc private func toggleShake(_ sender: NSMenuItem) {
        shakeDetector.isEnabled.toggle()
        sender.state = shakeDetector.isEnabled ? .on : .off
    }

    @objc private func setTransferModeMove(_ sender: NSMenuItem) {
        ShelfSettings.transferMode = .move
        updateTransferModeMenuState()
    }

    @objc private func setTransferModeCopy(_ sender: NSMenuItem) {
        ShelfSettings.transferMode = .copy
        updateTransferModeMenuState()
    }

    @objc private func transferModeDidChange() {
        updateTransferModeMenuState()
    }

    private func updateTransferModeMenuState() {
        guard let menu = statusItem?.menu else { return }
        guard let transferMenu = menu.items.first(where: { $0.title == "Transfer Mode" })?.submenu else { return }

        let isMove = ShelfSettings.transferMode == .move
        transferMenu.item(withTag: 200)?.state = isMove ? .on : .off
        transferMenu.item(withTag: 201)?.state = isMove ? .off : .on
    }

    @objc private func clearShelf() {
        shelfController.clear()
    }

    @objc private func shareShelf() {
        let urls = shelfController.items.map(\.url)
        guard !urls.isEmpty else { return }

        let picker = NSSharingServicePicker(items: urls)
        picker.show(
            relativeTo: shelfController.shareAnchorView.bounds,
            of: shelfController.shareAnchorView,
            preferredEdge: .maxY
        )
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}