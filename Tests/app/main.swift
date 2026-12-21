import AppKit
import ServiceManagement

// Run the real panel without launching AppDelegate, global shortcuts or the installed app.
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
UserDefaults.standard.removeObject(forKey: "autoClear")
UserDefaults.standard.removeObject(forKey: "shakeToSummon")
UserDefaults.standard.removeObject(forKey: "shakeSensitivity")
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

func recognizesShake(_ offsets: [CGFloat], step: Double = 0.02, vertical: Bool = false) -> Bool {
    let detector = ShakeDetector()
    return offsets.enumerated().contains { index, offset in
        let point = vertical ? NSPoint(x: 0, y: offset) : NSPoint(x: offset, y: 0)
        return detector.trackShake(at: point, time: 1 + Double(index) * step)
    }
}

check(recognizesShake([0, 25, 49, 50, 50, 49, 25, 0, 0, 1, 25, 50]), "a shake registers through pauses at the turns")
check(recognizesShake([0, 50, 0, 50], step: 0.21, vertical: true), "a vertical shake registers")
check(!recognizesShake([0, 50, 100, 80, 40]), "a single course correction is not a shake")
check(!recognizesShake([0, 100, 98, 101, 99, 102]), "small pointer jitter after a long drag is ignored")
check(!recognizesShake([0, 50, 0, 50], step: 0.3), "slow changes in direction are ignored")

let dragBoard = NSPasteboard.withUniqueName()
defer { dragBoard.releaseGlobally() }
let detector = ShakeDetector()
var summons = 0
detector.onShake = { summons += 1 }
var mouseTime = 1.0
func mouse(_ type: NSEvent.EventType, x: CGFloat = 0) {
    detector.handle(type, at: NSPoint(x: x, y: 0), time: mouseTime, pasteboard: dragBoard)
    mouseTime += 0.05
}
func shakePointer() {
    for x: CGFloat in [0, 100, 0, 100] { mouse(.leftMouseDragged, x: x) }
    mouseTime += 1
}

mouse(.leftMouseDown)
shakePointer()
check(summons == 0, "holding and shaking over empty space does not summon Shelf")
dragBoard.clearContents()
check(dragBoard.writeObjects([first as NSURL]), "prepare a file drag after pointer movement")
shakePointer()
check(summons == 1, "a fresh file drag can summon Shelf")
mouse(.leftMouseUp)
mouse(.leftMouseDown)
shakePointer()
check(summons == 1, "a previous drag's file cannot trigger a new click and shake")
dragBoard.clearContents()
dragBoard.setString("https://example.com", forType: .URL)
shakePointer()
check(summons == 1, "dragging a web link does not summon Shelf")
mouse(.leftMouseUp)
mouse(.leftMouseDown)
dragBoard.clearContents()
check(dragBoard.writeObjects([work.appendingPathComponent("missing.txt") as NSURL]), "prepare a missing file URL")
shakePointer()
check(summons == 1, "a missing file does not summon Shelf")
mouse(.leftMouseUp)
mouse(.leftMouseDown)
dragBoard.clearContents()
check(dragBoard.writeObjects([work as NSURL]), "prepare a directory drag")
shakePointer()
check(summons == 2, "a fresh directory drag can summon Shelf")
mouse(.leftMouseDragged, x: 0)
mouse(.leftMouseDragged, x: 100)
mouse(.leftMouseDragged, x: 0)
mouse(.leftMouseUp)
mouse(.leftMouseDragged, x: 100)
check(summons == 2, "releasing the mouse cancels an unfinished shake")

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
func advanceAndWake(_ seconds: Int) {
    now += .seconds(seconds)
    NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: NSWorkspace.shared)
}

let image = TempFileStore.shared.savePNG(data: Data("image".utf8), suggestedName: "test")!
let replacement = TempFileStore.shared.savePNG(data: Data("original".utf8), suggestedName: "test")!
timed.add(urls: [duplicate, other, image, replacement])
try files.moveItem(at: replacement, to: work.appendingPathComponent("saved.png"))
try Data("replacement".utf8).write(to: replacement, options: .withoutOverwriting)
timed.toggleNearCursor()
advanceAndWake(90)
timed.showNearCursor()
advanceAndWake(120)
check(timed.items.count == 4, "reopening cancels shelf expiration")
timed.hide()
advanceAndWake(119)
check(timed.items.count == 4, "hiding again starts a full two minutes")
advanceAndWake(1)
check(timed.items.isEmpty && !files.fileExists(atPath: image.path), "expiration on wake clears the shelf and its temporary image")
check(files.fileExists(atPath: duplicate.path) && files.fileExists(atPath: sameName.path)
      && (try? Data(contentsOf: replacement)) == Data("replacement".utf8), "expiration preserves originals, folders and replacement files")

timed.add(urls: [duplicate])
timed.hide()
advanceAndWake(115)
let interrupted = timed.beginDrag()!
advanceAndWake(60)
check(timed.items.count == 1, "an outgoing drag prevents expiration")
timed.finishDrag(interrupted, operation: [])
advanceAndWake(119)
check(timed.items.count == 1, "ending the drag restarts two full minutes")
advanceAndWake(1)
check(timed.items.isEmpty, "the hidden shelf expires after the drag")

timed.add(urls: [duplicate])
timed.hide()
advanceAndWake(115)
let picker = timed.beginShare()!
let service = NSSharingService(title: "Test", image: NSImage(), alternateImage: nil) {}
let sharing = picker.delegate!.sharingServicePicker!(picker, delegateFor: service)!
picker.delegate!.sharingServicePicker!(picker, didChoose: service)
let overlapping = timed.beginDrag()!
timed.finishDrag(overlapping, operation: .copy)
advanceAndWake(240)
check(timed.items.count == 1, "an ongoing share outlasts an overlapping drag")
sharing.sharingService!(service, didShareItems: [duplicate])
advanceAndWake(119)
check(timed.items.count == 1, "a completed share restarts the full countdown")
let cancelled = timed.beginShare()!
cancelled.delegate!.sharingServicePicker!(cancelled, didChoose: nil)
advanceAndWake(119)
check(timed.items.count == 1, "dismissing the share picker resets the countdown")
advanceAndWake(1)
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
advanceAndWake(120)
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
advanceAndWake(119)
toggle(autoClear, in: menu)
advanceAndWake(600)
check(menu.item(withTitle: autoClear)?.state == .off && timed.items.count == 1, "turning off Auto-Clear cancels expiration")
let shake = "Shake to Summon"
check(menu.item(withTitle: shake)?.state == .on, "Shake to Summon defaults to on")
let sensitivity = "Shake Sensitivity"
guard let levels = menu.item(withTitle: sensitivity)?.submenu else { fatalError("Missing Shake Sensitivity menu") }
check(levels.items.filter { $0.state == .on }.map(\.title) == ["Medium"] && !recognizesShake([0, 49, 0, 49]),
      "Medium defaults to a 50-point stroke")
toggle("Low", in: levels)
check(!recognizesShake([0, 120, 110, 120, 110, 120]), "Low ignores a small jiggle during a long drag")
check(!recognizesShake([0, 79, 0, 79]) && recognizesShake([0, 80, 0, 80]), "Low requires an 80-point stroke")
toggle("High", in: levels)
check(levels.items.filter { $0.state == .on }.map(\.title) == ["High"], "High replaces the previous checkmark")
check(!recognizesShake([0, 19, 0, 19]) && recognizesShake([0, 20, 0, 20]), "High requires a 20-point stroke")
toggle(shake, in: menu)
let reopened = AppDelegate(loginItem: loginItem)
reopened.configureMenuBar()
let reopenedMenu = reopened.statusItem.menu!
check(reopenedMenu.item(withTitle: sensitivity)?.submenu?.item(withTitle: "High")?.state == .on,
      "sensitivity survives relaunch even with Shake to Summon turned off")
check(reopenedMenu.item(withTitle: shake)?.state == .off && !ShakeDetector().isEnabled,
      "Shake to Summon stays off in the menu and detector across launches")
toggle("Toggle Shelf", in: menu)
check(timed.isPanelVisible, "Toggle Shelf works with shake disabled")
toggle("Toggle Shelf", in: menu)
check(reopenedMenu.item(withTitle: autoClear)?.state == .off, "Auto-Clear stays off across launches")
toggle(autoClear, in: menu)
advanceAndWake(119)
check(timed.items.count == 1, "turning on Auto-Clear starts a full countdown")
advanceAndWake(1)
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

final class IncomingDrag: NSObject, NSDraggingInfo {
    let draggingPasteboard = drop
    var draggingDestinationWindow: NSWindow? { nil }
    let draggingSourceOperationMask: NSDragOperation = .copy
    let draggingLocation = NSPoint.zero
    let draggedImageLocation = NSPoint.zero
    var draggedImage: NSImage? { nil }
    var draggingSource: Any? { nil }
    let draggingSequenceNumber = 1
    var draggingFormation: NSDraggingFormation = .none
    var animatesToDestination = false
    var numberOfValidItemsForDrop = 1
    let springLoadingHighlight: NSSpringLoadingHighlight = .none
    func resetSpringLoading() {}
    func slideDraggedImage(to screenPoint: NSPoint) {}
    func enumerateDraggingItems(options: NSDraggingItemEnumerationOptions, for view: NSView?, classes: [AnyClass],
                                searchOptions: [NSPasteboard.ReadingOptionKey: Any],
                                using block: (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void) {}
}

let incoming = IncomingDrag()
let target = ShelfScrollView(frame: .zero)
target.controller = timed
timed.add(urls: [duplicate])
_ = target.draggingEntered(incoming)
target.draggingExited(incoming)
_ = target.draggingEntered(incoming)
target.draggingExited(incoming)
timed.hide()
advanceAndWake(121)
check(timed.items.count == 1, "leaving the drop area does not end an incoming drag")
target.draggingEnded(incoming)
advanceAndWake(119)
check(timed.items.count == 1, "a drag ending elsewhere starts a full countdown")
advanceAndWake(1)
check(timed.items.isEmpty, "re-entering the drop area does not hold the shelf open after release")
