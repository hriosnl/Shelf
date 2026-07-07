import AppKit
import UniformTypeIdentifiers

enum PasteboardReader {
    static func urls(from pasteboard: NSPasteboard) -> [URL] {
        var urls: [URL] = []
        var seen = Set<String>()

        func append(_ url: URL) {
            let key = url.standardizedFileURL.path
            guard seen.insert(key).inserted else { return }
            urls.append(url.standardizedFileURL)
        }

        let options: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingFileURLsOnly: true
        ]

        if let fileURLs = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] {
            fileURLs.forEach(append)
        }

        if urls.isEmpty, let plainURL = pasteboard.string(forType: .URL), let url = URL(string: plainURL), url.isFileURL {
            append(url)
        }

        if urls.isEmpty {
            urls.append(contentsOf: imageURLs(from: pasteboard))
        }

        return urls
    }

    private static func imageURLs(from pasteboard: NSPasteboard) -> [URL] {
        if let png = pasteboard.data(forType: .png),
           let url = TempFileStore.savePNG(data: png, suggestedName: "web-image") {
            return [url]
        }

        if let tiff = pasteboard.data(forType: .tiff),
           let image = NSImage(data: tiff),
           let url = TempFileStore.saveImage(image, suggestedName: "web-image") {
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