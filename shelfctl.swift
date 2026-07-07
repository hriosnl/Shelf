import Foundation

let supportDirectory: URL = {
    let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Shelf", isDirectory: true)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}()

let commandURL = supportDirectory.appendingPathComponent("command.json")
let statusURL = supportDirectory.appendingPathComponent("status.json")

let args = Array(CommandLine.arguments.dropFirst())
guard let action = args.first else {
    fputs("Usage: shelfctl <toggle|show|hide|clear|add|remove|setMode|status> [paths...]\n", stderr)
    exit(1)
}

var payload: [String: Any] = ["action": action]
if action == "setMode" {
    if let mode = args.dropFirst().first {
        payload["mode"] = mode
    }
} else if args.count > 1 {
    payload["paths"] = Array(args.dropFirst())
}

guard let data = try? JSONSerialization.data(withJSONObject: payload) else {
    fputs("Failed to encode command\n", stderr)
    exit(1)
}

try data.write(to: commandURL, options: .atomic)

if action == "status" {
    usleep(500_000)
    if let statusData = try? Data(contentsOf: statusURL), let json = String(data: statusData, encoding: .utf8) {
        print(json)
    } else {
        print("{\"itemCount\":0,\"items\":[]}")
    }
}