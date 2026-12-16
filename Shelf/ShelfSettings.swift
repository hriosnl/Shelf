import Foundation

enum TransferMode: String, Codable {
    case move
    case copy
}

enum ShelfSettings {
    private static let shakeKey = "shakeToSummon"
    private static let autoClearKey = "autoClear"
    private static let transferModeKey = "transferMode"

    private static func enabledByDefault(_ key: String) -> Bool {
        UserDefaults.standard.object(forKey: key) as? Bool ?? true
    }

    static var shakeToSummon: Bool {
        get { enabledByDefault(shakeKey) }
        set { UserDefaults.standard.set(newValue, forKey: shakeKey) }
    }

    static var autoClear: Bool {
        get { enabledByDefault(autoClearKey) }
        set { UserDefaults.standard.set(newValue, forKey: autoClearKey) }
    }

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
