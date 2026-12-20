import AppKit
import ServiceManagement

protocol LoginItem {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
}

extension SMAppService: LoginItem {}

final class AppDelegate: NSObject, NSApplicationDelegate, ShelfControllerDelegate, NSMenuDelegate {
    private let shelfController: ShelfController
    private let loginItem: LoginItem
    private let loginToggle = NSMenuItem(title: "Launch at Login", action: #selector(toggleLogin), keyEquivalent: "")
    private var requestedAccessibility = false
    private let hotkeyManager = HotkeyManager()
    private let shakeDetector = ShakeDetector()
    private var testBridge: TestBridge?
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    init(shelfController: ShelfController = ShelfController(), loginItem: LoginItem = SMAppService.mainApp) {
        self.shelfController = shelfController
        self.loginItem = loginItem
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        testBridge = TestBridge(controller: shelfController)
        configureMenuBar()
        configureTriggers()
    }

    func applicationWillTerminate(_ notification: Notification) {
        shelfController.clear()
        shakeDetector.stop()
    }

    func shelfItemsDidChange() {
        let count = shelfController.items.count
        statusItem.button?.title = count == 0 ? "" : String(count)
    }

    func configureMenuBar() {
        shelfController.delegate = self
        shelfItemsDidChange()
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "tray.and.arrow.down.fill", accessibilityDescription: "Shelf")
            button.imagePosition = .imageLeading
            button.image?.isTemplate = true
            button.action = #selector(toggleShelf)
            button.target = self
        }

        let menu = NSMenu()
        menu.delegate = self

        let toggleItem = NSMenuItem(title: "Toggle Shelf", action: #selector(toggleShelf), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)
        menu.addItem(.separator())

        let shakeItem = NSMenuItem(title: "Shake to Summon", action: #selector(toggleShake), keyEquivalent: "")
        shakeItem.target = self
        shakeItem.state = shakeDetector.isEnabled ? .on : .off
        shakeItem.tag = 100
        menu.addItem(shakeItem)

        let sensitivityMenu = NSMenu()
        for level in ShakeSensitivity.allCases {
            let item = NSMenuItem(title: level.rawValue.capitalized, action: #selector(setShakeSensitivity), keyEquivalent: "")
            item.target = self
            item.representedObject = level
            item.state = shakeDetector.sensitivity == level ? .on : .off
            sensitivityMenu.addItem(item)
        }
        let sensitivityItem = NSMenuItem(title: "Shake Sensitivity", action: nil, keyEquivalent: "")
        sensitivityItem.submenu = sensitivityMenu
        menu.addItem(sensitivityItem)

        let autoClear = NSMenuItem(title: "Auto-Clear Shelf (2 min)", action: #selector(toggleAutoClear), keyEquivalent: "")
        autoClear.target = self
        autoClear.state = shelfController.autoClearEnabled ? .on : .off
        menu.addItem(autoClear)

        loginToggle.target = self
        menu.addItem(loginToggle)
        refreshLoginState()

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

        statusItem.menu = menu
        updateTransferModeMenuState()
    }

    private func configureTriggers() {
        hotkeyManager.register { [weak self] in
            self?.toggleShelf()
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

    private func requestAccessibilityIfNeeded() {
        guard shakeDetector.isEnabled, !requestedAccessibility else { return }
        requestedAccessibility = true
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    @objc private func toggleShelf() {
        shelfController.toggleNearCursor()
        if shelfController.isPanelVisible { requestAccessibilityIfNeeded() }
    }

    @objc private func toggleShake(_ sender: NSMenuItem) {
        shakeDetector.isEnabled.toggle()
        sender.state = shakeDetector.isEnabled ? .on : .off
        requestAccessibilityIfNeeded()
    }

    @objc private func setShakeSensitivity(_ sender: NSMenuItem) {
        guard let level = sender.representedObject as? ShakeSensitivity else { return }
        shakeDetector.sensitivity = level
        for item in sender.menu?.items ?? [] {
            item.state = item === sender ? .on : .off
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshLoginState()
    }

    private func refreshLoginState() {
        loginToggle.state = loginItem.status == .enabled ? .on : .off
    }

    @objc private func toggleLogin() {
        defer { refreshLoginState() }
        do {
            switch loginItem.status {
            case .enabled:
                try loginItem.unregister()
            case .requiresApproval:
                SMAppService.openSystemSettingsLoginItems()
            default:
                try loginItem.register()
                if loginItem.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            }
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    @objc private func toggleAutoClear(_ sender: NSMenuItem) {
        shelfController.autoClearEnabled.toggle()
        sender.state = shelfController.autoClearEnabled ? .on : .off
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
        guard let menu = statusItem.menu else { return }
        guard let transferMenu = menu.items.first(where: { $0.title == "Transfer Mode" })?.submenu else { return }

        let isMove = ShelfSettings.transferMode == .move
        transferMenu.item(withTag: 200)?.state = isMove ? .on : .off
        transferMenu.item(withTag: 201)?.state = isMove ? .off : .on
    }

    @objc private func clearShelf() {
        shelfController.clear()
    }

    @objc private func shareShelf() {
        guard let button = statusItem.button else { return }
        shelfController.beginShare()?.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
