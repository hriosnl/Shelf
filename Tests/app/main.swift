import AppKit

// Run the real panel without launching AppDelegate, global shortcuts or the installed app.
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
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
