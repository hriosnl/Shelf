import Foundation

enum ShelfCommand: Codable {
    case toggle, show, hide, clear, status
    case add([String])
    case remove([String])
    case setMode(TransferMode)
}

// One request and reply per invocation. A caller waits for its own reply before returning.
struct ShelfMailbox {
    private struct Request: Codable {
        let command: ShelfCommand
        let expires: Date
    }

    private let directory: URL
    private let files = FileManager.default

    init() throws {
        if let path = ProcessInfo.processInfo.environment["SHELF_AUTOMATION_DIR"], !path.isEmpty {
            directory = URL(fileURLWithPath: path, isDirectory: true)
        } else {
            directory = files.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Shelf/Commands", isDirectory: true)
        }
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func send(_ command: ShelfCommand, timeout: TimeInterval = 4) throws -> Data {
        let id = directory.appendingPathComponent(UUID().uuidString)
        let request = id.appendingPathExtension("request")
        let reply = id.appendingPathExtension("reply")
        let message = Request(command: command, expires: Date().addingTimeInterval(timeout))
        try JSONEncoder().encode(message).write(to: request, options: .atomic)
        defer {
            unlink(request.path)
            unlink(reply.path)
        }

        while Date() < message.expires {
            if let data = try? Data(contentsOf: reply) { return data }
            Thread.sleep(forTimeInterval: 0.025)
        }
        throw NSError(domain: "Shelf", code: 1, userInfo: [
            NSLocalizedDescriptionKey: "Timed out waiting for Shelf. Check that the matching app is running."
        ])
    }

    func receive(_ perform: (ShelfCommand) throws -> Data) throws {
        let entries = try files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        for url in entries where url.pathExtension == "request" {
            let id = url.deletingPathExtension()
            guard UUID(uuidString: id.lastPathComponent) != nil,
                  let data = try? Data(contentsOf: url),
                  let request = try? JSONDecoder().decode(Request.self, from: data) else { continue }
            // Claim before acting. Another app instance or a timed-out caller may win.
            guard unlink(url.path) == 0, Date() < request.expires else { continue }
            let result = try perform(request.command)
            if Date() < request.expires {
                try result.write(to: id.appendingPathExtension("reply"), options: .atomic)
            }
        }
    }
}
