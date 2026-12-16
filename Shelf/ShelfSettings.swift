import Foundation

enum TransferMode: String, Codable {
    case move
    case copy
}

enum ShelfSettings {
    static var shakeToSummon: Bool {
        get { UserDefaults.standard.object(forKey: "shakeToSummon") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "shakeToSummon") }
    }

    static var autoClear: Bool {
        get { UserDefaults.standard.object(forKey: "autoClear") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "autoClear") }
    }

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
