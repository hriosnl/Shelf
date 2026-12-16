import Foundation

enum TransferMode: String, Codable {
    case move
    case copy
}

enum ShelfSettings {
    private static let transferModeKey = "transferMode"

    static var transferMode: TransferMode {
        get {
            guard
                let raw = UserDefaults.standard.string(forKey: transferModeKey),
                let mode = TransferMode(rawValue: raw)
            else {
                return .move
            }
            return mode
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: transferModeKey)
            NotificationCenter.default.post(name: .shelfTransferModeDidChange, object: nil)
        }
    }
}

extension Notification.Name {
    static let shelfTransferModeDidChange = Notification.Name("ShelfTransferModeDidChange")
}