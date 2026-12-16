import Foundation

let files = FileManager.default
let sandbox = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let root = sandbox.appendingPathComponent("Shelf", isDirectory: true)
precondition(sandbox.lastPathComponent.hasPrefix("shelf-cleanup."))
let store = TempFileStore(directory: root)

func check(_ condition: Bool, _ message: String) {
    guard condition else {
        fputs("FAIL: \(message)\n", stderr)
        exit(1)
    }
    print("PASS: \(message)")
}

let sibling = sandbox.appendingPathComponent("Shelf-old/notes.txt")
try files.createDirectory(at: sibling.deletingLastPathComponent(), withIntermediateDirectories: true)
let original = Data("user file".utf8)
try original.write(to: sibling)
store.cleanup([sibling])
check((try? Data(contentsOf: sibling)) == original, "a similar folder name never grants ownership")

func stageImage() -> URL {
    guard let url = store.savePNG(data: Data("image".utf8), suggestedName: "web-image") else {
        fatalError("Could not create the temporary image")
    }
    return url.standardizedFileURL
}

let image = stageImage()
let otherSession = TempFileStore(directory: root)
otherSession.cleanup([image])
check(files.fileExists(atPath: image.path), "another session cannot clean up this session's image")
let userFile = root.appendingPathComponent("web-image-user.png")
try original.write(to: userFile)
check(store.owns(image) && !store.owns(userFile), "only generated images belong to Shelf")
store.cleanup([root, userFile, image])
check((try? Data(contentsOf: userFile)) == original, "the folder and its user files survive cleanup")
check(!files.fileExists(atPath: image.path) && !store.owns(image), "a staged image is cleaned up")

let source = stageImage()
let destination = sandbox.appendingPathComponent("moved.png")
try files.moveItem(at: source, to: destination)
try original.write(to: source)
check(!store.owns(source), "a replacement is not reported as temporary")
store.cleanup([source])
check(files.fileExists(atPath: destination.path), "the moved image survives")
check((try? Data(contentsOf: source)) == original, "a replacement at the old path survives")

let linked = stageImage()
try files.removeItem(at: linked)
try files.createSymbolicLink(at: linked, withDestinationURL: userFile)
store.cleanup([linked])
check((try? files.destinationOfSymbolicLink(atPath: linked.path)) != nil, "a replacement symlink survives")
check((try? Data(contentsOf: userFile)) == original, "the symlink target survives")

let folder = stageImage()
try files.removeItem(at: folder)
try files.createDirectory(at: folder, withIntermediateDirectories: false)
let child = folder.appendingPathComponent("keep.txt")
try original.write(to: child)
store.cleanup([folder])
check((try? Data(contentsOf: child)) == original, "a replacement folder and its contents survive")

let copied = stageImage()
let copy = sandbox.appendingPathComponent("copy.png")
try files.copyItem(at: copied, to: copy)
store.cleanup([copied, copy])
check(files.fileExists(atPath: copy.path) && !files.fileExists(atPath: copied.path), "cleanup leaves a copy alone")

let missing = stageImage()
try files.moveItem(at: missing, to: sandbox.appendingPathComponent("elsewhere.png"))
store.cleanup([missing])
try original.write(to: missing)
store.cleanup([missing])
check((try? Data(contentsOf: missing)) == original, "repeated cleanup leaves a reused path alone")
