import Foundation

/// Shared App Group configuration used by both FlowKey and FlowKeyExtension.
enum AppGroup {
    static let identifier = "group.com.flowkey.shared"

    static let defaults: UserDefaults = UserDefaults(suiteName: identifier) ?? .standard

    enum Keys {
        static let hapticsEnabled = "flowkey.hapticsEnabled"
        static let aiProvider = "flowkey.aiProvider"
        static let aiAPIKey = "flowkey.aiAPIKey"
        static let latestDictation = "flowkey.latestDictation"
        static let lastPasteboardCapture = "flowkey.lastPasteboardCapture"
        static let didSeedSnippets = "flowkey.didSeedSnippets"
    }

    static func registerDefaults() {
        defaults.register(defaults: [
            Keys.hapticsEnabled: true,
            Keys.aiProvider: AIProvider.off.rawValue,
            Keys.aiAPIKey: ""
        ])
    }

    static var hapticsEnabled: Bool {
        guard let value = defaults.object(forKey: Keys.hapticsEnabled) as? Bool else {
            return true
        }
        return value
    }

    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }
}
