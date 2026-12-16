import Foundation

@main
struct ShelfCLI {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        let values = Array(args.dropFirst())
        let command: ShelfCommand
        switch args.first {
        case "toggle": command = .toggle
        case "show": command = .show
        case "hide": command = .hide
        case "clear": command = .clear
        case "status": command = .status
        case "add" where !values.isEmpty: command = .add(values)
        case "remove" where !values.isEmpty: command = .remove(values)
        case "setMode" where values.count == 1:
            guard let mode = TransferMode(rawValue: values[0]) else { usage() }
            command = .setMode(mode)
        default: usage()
        }

        do {
            let reply = try ShelfMailbox().send(command)
            if case .status = command {
                print(String(decoding: reply, as: UTF8.self))
            }
        } catch {
            fputs("shelfctl: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    private static func usage() -> Never {
        fputs("Usage: shelfctl toggle|show|hide|clear|status|add <paths...>|remove <paths...>|setMode copy|move\n", stderr)
        exit(2)
    }
}
