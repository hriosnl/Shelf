import AppKit

enum TempFileStore {
    static let directory: URL = {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("Shelf", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }()

    static func savePNG(data: Data, suggestedName: String) -> URL? {
        let sanitized = suggestedName
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        let fileName = "\(sanitized)-\(UUID().uuidString.prefix(8)).png"
        let url = directory.appendingPathComponent(fileName)

        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    static func saveImage(_ image: NSImage, suggestedName: String) -> URL? {
        guard
            let tiff = image.tiffRepresentation,
            let bitmap = NSBitmapImageRep(data: tiff),
            let png = bitmap.representation(using: .png, properties: [:])
        else {
            return nil
        }

        return savePNG(data: png, suggestedName: suggestedName)
    }

    static func cleanup(_ urls: [URL]) {
        let root = directory.path
        for url in urls where url.path.hasPrefix(root) {
            try? FileManager.default.removeItem(at: url)
        }
    }
}