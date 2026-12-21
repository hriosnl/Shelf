import AppKit
import UniformTypeIdentifiers

enum PasteboardReader {
    static func urls(from pasteboard: NSPasteboard) -> [URL] {
        let files = fileURLs(from: pasteboard)
        return files.isEmpty ? imageURLs(from: pasteboard) : files
    }

    static func fileURLs(from pasteboard: NSPasteboard) -> [URL] {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingFileURLsOnly: true
        ]

        if let fileURLs = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL],
           !fileURLs.isEmpty {
            return fileURLs
        }

        if let plainURL = pasteboard.string(forType: .URL), let url = URL(string: plainURL), url.isFileURL {
            return [url]
        }

        return []
    }

    private static func imageURLs(from pasteboard: NSPasteboard) -> [URL] {
        if let png = pasteboard.data(forType: .png),
           let url = TempFileStore.shared.savePNG(data: png, suggestedName: "web-image") {
            return [url]
        }

        if let tiff = pasteboard.data(forType: .tiff),
           let image = NSImage(data: tiff),
           let url = TempFileStore.shared.saveImage(image, suggestedName: "web-image") {
            return [url]
        }

        return []
    }

    static func acceptedDragOperations(for pasteboard: NSPasteboard) -> NSDragOperation {
        if pasteboard.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) {
            return .copy
        }

        if pasteboard.types?.contains(where: { $0 == .png || $0 == .tiff }) == true {
            return .copy
        }

        if pasteboard.types?.contains(.fileURL) == true {
            return .copy
        }

        return []
    }
}
