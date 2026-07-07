import AppKit
import QuickLookThumbnailing

enum ThumbnailLoader {
    private static let cache = NSCache<NSString, NSImage>()

    static func thumbnail(for url: URL, size: CGSize, completion: @escaping (NSImage?) -> Void) {
        let key = "\(url.path)|\(Int(size.width))x\(Int(size.height))" as NSString

        if let cached = cache.object(forKey: key) {
            completion(cached)
            return
        }

        let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
        if isDirectory {
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            icon.size = size
            cache.setObject(icon, forKey: key)
            completion(icon)
            return
        }

        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: size,
            scale: NSScreen.main?.backingScaleFactor ?? 2,
            representationTypes: .all
        )

        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
            DispatchQueue.main.async {
                if let representation {
                    let image = representation.nsImage
                    cache.setObject(image, forKey: key)
                    completion(image)
                } else {
                    let icon = NSWorkspace.shared.icon(forFile: url.path)
                    icon.size = size
                    cache.setObject(icon, forKey: key)
                    completion(icon)
                }
            }
        }
    }
}