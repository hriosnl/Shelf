import AppKit
import ServiceManagement

// Run the real panel without launching AppDelegate, global shortcuts or the installed app.
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
UserDefaults.standard.removeObject(forKey: "autoClear")
UserDefaults.standard.removeObject(forKey: "shakeToSummon")
let controller = ShelfController()
let files = FileManager.default
let work = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true).standardizedFileURL
precondition(work.lastPathComponent.hasPrefix("shelf-app."))
if CommandLine.arguments.last == "--bridge" {
    guard let bridge = TestBridge(controller: controller) else { fatalError("No isolated test bridge") }
    withExtendedLifetime(bridge) { app.run() }
    exit(0)
}

let first = work.appendingPathComponent("a.txt")
let second = work.appendingPathComponent("b.txt")
let later = work.appendingPathComponent("later.txt")
let batch = [first, second]
for url in batch + [later] {
    try Data(url.lastPathComponent.utf8).write(to: url, options: .withoutOverwriting)
}

func check(_ passed: Bool, _ message: String) {
    guard passed else {
        fputs("FAIL: \(message)\n", stderr)
        exit(1)
    }
    print("PASS: \(message)")
}

controller.add(urls: batch)
ShelfSettings.transferMode = .move
let move = controller.beginDrag()!
ShelfSettings.transferMode = .copy
check(move.allowedOperations == [.move, .copy], "Move allows the destination to copy")
controller.add(urls: [later])
for source in batch {
    let destination = work.appendingPathComponent("moved-" + source.lastPathComponent)
    try files.moveItem(at: source, to: destination)
}
controller.finishDrag(move, operation: .move)
check(controller.items.map(\.url) == [later], "a completed Move removes only the original batch")

let copy = controller.beginDrag()!
check(copy.allowedOperations == .copy && copy.urls == [later], "Copy advertises only copy")
let duplicate = work.appendingPathComponent("copy.txt")
try files.copyItem(at: later, to: duplicate)
controller.finishDrag(copy, operation: .copy)
check(controller.items.map(\.url) == [later] && files.contentsEqual(atPath: later.path, andPath: duplicate.path),
      "Copy keeps the source staged and the destination intact")

ShelfSettings.transferMode = .move
let fallback = controller.beginDrag()!
controller.finishDrag(fallback, operation: .copy)
check(controller.items.map(\.url) == [later], "Move falling back to Copy keeps the batch")
controller.finishDrag(controller.beginDrag()!, operation: [])
check(controller.items.map(\.url) == [later], "Cancel keeps the batch")

let last = controller.beginDrag()!
try files.moveItem(at: later, to: work.appendingPathComponent("moved-later.txt"))
controller.finishDrag(last, operation: .move)
check(controller.items.isEmpty && controller.isPanelVisible, "Move leaves the empty panel open")
check(controller.beginDrag() == nil, "an empty shelf cannot start a drag")

let other = work.appendingPathComponent("other")
try files.createDirectory(at: other, withIntermediateDirectories: false)
let sameName = other.appendingPathComponent("copy.txt")
try files.copyItem(at: duplicate, to: sameName)
let equivalent = other.appendingPathComponent("../copy.txt")
controller.add(urls: [duplicate, duplicate, equivalent, sameName])
check(controller.items.map(\.url) == [duplicate, sameName], "one item per standardized path in first-seen order")
let originalIDs = controller.items.map(\.id)
controller.add(urls: [sameName, equivalent, duplicate])
check(controller.items.map(\.id) == originalIDs, "later drops preserve staged items and their order")
controller.clear()
check(files.fileExists(atPath: duplicate.path) && files.fileExists(atPath: sameName.path), "Clear keeps both originals")

let drop = NSPasteboard.withUniqueName()
defer { drop.releaseGlobally() }
check(drop.writeObjects([duplicate, sameName, duplicate] as [NSURL]), "prepare an isolated file drop")
controller.add(urls: PasteboardReader.urls(from: drop))
check(controller.items.map(\.url) == [duplicate, sameName], "pasteboard drops follow the same path rule")
controller.clear()

var now = ContinuousClock.now
let timed = ShelfController(now: { now })
func advance(_ seconds: Int) {
    now += .seconds(seconds)
    NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: NSWorkspace.shared)
}

let image = TempFileStore.shared.savePNG(data: Data("image".utf8), suggestedName: "test")!
let replacement = TempFileStore.shared.savePNG(data: Data("original".utf8), suggestedName: "test")!
timed.add(urls: [duplicate, other, image, replacement])
try files.moveItem(at: replacement, to: work.appendingPathComponent("saved.png"))
try Data("replacement".utf8).write(to: replacement, options: .withoutOverwriting)
timed.toggleNearCursor()
advance(90)
timed.showNearCursor()
advance(120)
check(timed.items.count == 4, "reopening cancels shelf expiration")
timed.hide()
advance(119)
check(timed.items.count == 4, "hiding again starts a full two minutes")
advance(1)
check(timed.items.isEmpty && !files.fileExists(atPath: image.path), "expiration on wake clears the shelf and its temporary image")
check(files.fileExists(atPath: duplicate.path) && files.fileExists(atPath: sameName.path)
      && (try? Data(contentsOf: replacement)) == Data("replacement".utf8), "expiration preserves originals, folders and replacement files")

timed.add(urls: [duplicate])
timed.hide()
advance(115)
let interrupted = timed.beginDrag()!
advance(60)
check(timed.items.count == 1, "an outgoing drag prevents expiration")
timed.finishDrag(interrupted, operation: [])
advance(119)
check(timed.items.count == 1, "ending the drag restarts two full minutes")
advance(1)
check(timed.items.isEmpty, "the hidden shelf expires after the drag")

timed.add(urls: [duplicate])
timed.hide()
advance(115)
let picker = timed.beginShare()!
let service = NSSharingService(title: "Test", image: NSImage(), alternateImage: nil) {}
let sharing = picker.delegate!.sharingServicePicker!(picker, delegateFor: service)!
picker.delegate!.sharingServicePicker!(picker, didChoose: service)
let overlapping = timed.beginDrag()!
timed.finishDrag(overlapping, operation: .copy)
advance(240)
check(timed.items.count == 1, "an ongoing share outlasts an overlapping drag")
sharing.sharingService!(service, didShareItems: [duplicate])
advance(119)
check(timed.items.count == 1, "a completed share restarts the full countdown")
let cancelled = timed.beginShare()!
cancelled.delegate!.sharingServicePicker!(cancelled, didChoose: nil)
advance(119)
check(timed.items.count == 1, "dismissing the share picker resets the countdown")
advance(1)
check(timed.items.isEmpty, "the hidden shelf expires after sharing ends")

final class TestLoginItem: LoginItem {
    var status: SMAppService.Status = .notRegistered
    func register() { status = .enabled }
    func unregister() { status = .notRegistered }
}
let loginItem = TestLoginItem()
let delegate = AppDelegate(shelfController: timed, loginItem: loginItem)
delegate.configureMenuBar()
let button = delegate.statusItem.button!
let menu = delegate.statusItem.menu!
check(button.title.isEmpty, "empty shelf has no menu bar count")
timed.add(urls: [duplicate, sameName, other])
timed.finishDrag(timed.beginDrag()!, operation: .copy)
timed.hide()
check(button.title == "3", "Copy and hiding preserve the menu bar count")
timed.remove(item: timed.items[0])
check(button.title == "2", "removing a staged item updates the menu bar count")
advance(120)
check(button.title.isEmpty, "expiration leaves only the menu bar icon")

func toggle(_ title: String, in menu: NSMenu) {
    let index = menu.indexOfItem(withTitle: title)
    check(index >= 0, "menu includes \(title)")
    menu.performActionForItem(at: index)
}
let autoClear = "Auto-Clear Shelf (2 min)"
check(menu.item(withTitle: autoClear)?.state == .on, "Auto-Clear defaults to on")
timed.add(urls: [duplicate])
timed.toggleNearCursor()
advance(119)
toggle(autoClear, in: menu)
advance(600)
check(menu.item(withTitle: autoClear)?.state == .off && timed.items.count == 1, "turning off Auto-Clear cancels expiration")
let shake = "Shake to Summon"
check(menu.item(withTitle: shake)?.state == .on, "Shake to Summon defaults to on")
toggle(shake, in: menu)
let reopened = AppDelegate(loginItem: loginItem)
reopened.configureMenuBar()
check(reopened.statusItem.menu?.item(withTitle: shake)?.state == .off && !ShakeDetector().isEnabled,
      "Shake to Summon stays off in the menu and detector across launches")
toggle("Toggle Shelf", in: menu)
check(timed.isPanelVisible, "Toggle Shelf works with shake disabled")
toggle("Toggle Shelf", in: menu)
check(reopened.statusItem.menu?.item(withTitle: autoClear)?.state == .off, "Auto-Clear stays off across launches")
toggle(autoClear, in: menu)
advance(119)
check(timed.items.count == 1, "turning on Auto-Clear starts a full countdown")
advance(1)
check(timed.items.isEmpty, "Auto-Clear works after re-enabling")

let login = "Launch at Login"
check(menu.item(withTitle: login)?.state == .off && loginItem.status == .notRegistered, "launch at login starts off")
toggle(login, in: menu)
check(loginItem.status == .enabled && menu.item(withTitle: login)?.state == .on, "opting in registers the login item")
toggle(login, in: menu)
check(loginItem.status == .notRegistered && menu.item(withTitle: login)?.state == .off, "opting out unregisters it")
loginItem.status = .enabled
menu.delegate!.menuWillOpen!(menu)
check(menu.item(withTitle: login)?.state == .on, "opening the menu reflects macOS login item status")
loginItem.status = .requiresApproval
menu.delegate!.menuWillOpen!(menu)
check(menu.item(withTitle: login)?.state == .off && loginItem.status == .requiresApproval, "system revocation is respected")
