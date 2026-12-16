import Foundation

struct ShelfItem: Identifiable, Equatable {
    let id: UUID
    let url: URL
    var isTemporary: Bool { TempFileStore.owns(url) }

    init(url: URL) {
        self.id = UUID()
        self.url = url
    }

    var displayName: String {
        url.lastPathComponent
    }

    var isDirectory: Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
    }
}
