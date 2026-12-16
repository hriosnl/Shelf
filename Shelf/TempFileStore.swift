import AppKit

enum TempFileStore {
    // A drag can move an image away and leave a different file at its old path.
    private struct ImageIdentity: Equatable {
        let device: dev_t
        let inode: ino_t
        let changeSeconds: time_t
        let changeNanoseconds: Int

        init?(_ path: String) {
            var info = stat()
            guard lstat(path, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { return nil }
            device = info.st_dev
            inode = info.st_ino
            changeSeconds = info.st_ctimespec.tv_sec
            changeNanoseconds = info.st_ctimespec.tv_nsec
        }
    }

    private static var createdImages: [String: ImageIdentity] = [:]
    private static let directory: URL = {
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
        let url = directory.appendingPathComponent(fileName).standardizedFileURL

        do {
            try data.write(to: url, options: .withoutOverwriting)
            guard let identity = ImageIdentity(url.path) else { return nil }
            createdImages[url.path] = identity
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

    static func owns(_ url: URL) -> Bool {
        guard let original = createdImages[url.path] else { return false }
        return ImageIdentity(url.path) == original
    }

    static func cleanup(_ urls: [URL]) {
        for url in urls {
            let path = url.path
            guard let original = createdImages.removeValue(forKey: path),
                  ImageIdentity(path) == original else { continue }
            // Never recursively remove a directory, even if the path changes again.
            unlink(path)
        }
    }
}
