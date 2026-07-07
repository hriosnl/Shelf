import Foundation

struct ShelfItem: Identifiable, Equatable {
    let id: UUID
    let url: URL
    let isTemporary: Bool

    init(url: URL, isTemporary: Bool = false) {
        self.id = UUID()
        self.url = url
        self.isTemporary = isTemporary
    }

    var displayName: String {
        url.lastPathComponent
    }

    var isDirectory: Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
    }
}