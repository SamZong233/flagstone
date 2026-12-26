import Foundation

// Pure, backend-agnostic classification of a flag into one `FlagCategory`.
// Rule order (first match wins), all comparisons case-insensitive:
//   1. the flag's domain, by exact match then by prefix;
//   2. keywords in the flag's name;
//   3. `.system` as the catch-all.
// The tables are plain `static let`s so the mapping is auditable in one place.

enum FlagClassifier {
    static func category(for flag: Flag) -> FlagCategory {
        category(domain: flag.domain, name: flag.name)
    }

    static func category(domain: String, name: String) -> FlagCategory {
        let normalizedDomain = domain.lowercased()
        if let exact = domainMap[normalizedDomain] {
            return exact
        }
        if let byPrefix = categoryForDomainPrefix(normalizedDomain) {
            return byPrefix
        }
        if let byKeyword = categoryForNameKeyword(name.lowercased()) {
            return byKeyword
        }
        return .system
    }

    /// Exact domain name (lowercased) → category. Covers the domains named in
    /// the spec plus other common iOS feature-flag domains.
    static let domainMap: [String: FlagCategory] = [
        // Appearance & Liquid Glass
        "uikit": .appearance,
        "swiftui": .appearance,
        "iconservices": .appearance,
        "coreanimation": .appearance,
        "quartzcore": .appearance,
        "wallpaper": .appearance,
        "materials": .appearance,
        "solarium": .appearance,

        // Home & Lock Screen
        "springboard": .homeLock,
        "frontboard": .homeLock,
        "backboard": .homeLock,
        "coversheet": .homeLock,
        "pocket": .homeLock,
        "posterboard": .homeLock,
        "posterkit": .homeLock,

        // Spotlight & Search
        "spotlight": .spotlight,
        "spotlightknowledge": .spotlight,
        "corespotlight": .spotlight,
        "searchui": .spotlight,

        // Notifications
        "notifications": .notifications,
        "usernotifications": .notifications,
        "notificationcenter": .notifications,

        // Camera & Photos
        "camera": .cameraPhotos,
        "cameraui": .cameraPhotos,
        "documentcamera": .cameraPhotos,
        "photos": .cameraPhotos,
        "photokit": .cameraPhotos,
        "photolibrary": .cameraPhotos,

        // Messaging
        "messages": .messaging,
        "imessage": .messaging,
        "sharing": .messaging,
        "chatkit": .messaging,

        // Media & Audio
        "mediaplayer": .media,
        "swiftmedia": .media,
        "applemediaservices": .media,
        "avfoundation": .media,
        "mediaremote": .media,
        "music": .media,
        "audio": .media,
        "coreaudio": .media,

        // Intelligence & Siri
        "siri": .intelligence,
        "intelligence": .intelligence,
        "appleintelligence": .intelligence,
        "corecdp": .intelligence,
        "assistant": .intelligence,
        "proactive": .intelligence,

        // Privacy & Security
        "passwords": .privacy,
        "keychain": .privacy,
        "privacy": .privacy,
        "security": .privacy,
        "localauthentication": .privacy,
        "authkit": .privacy,
        "tcc": .privacy,

        // Networking
        "telephony": .connectivity,
        "coretelephony": .connectivity,
        "wifi": .connectivity,
        "ids": .connectivity,
        "bluetooth": .connectivity,
        "networkextension": .connectivity,
        "wirelessproximity": .connectivity,
        "cellular": .connectivity,

        // Keyboard & Input
        "keyboard": .keyboard,
        "uikeyboard": .keyboard,
        "textinput": .keyboard,

        // Accessibility
        "accessibility": .accessibility,
        "assistivetouch": .accessibility,
        "voiceover": .accessibility,

        // Developer & Internal
        "developer": .developer,
        "coredevelopertools": .developer,
        "developertools": .developer,
        "internal": .developer,
        "diagnostics": .developer,
        "instruments": .developer,
    ]

    /// Lowercased domain prefix → category, for the families whose domains come
    /// in many suffixed variants (e.g. `TelephonyUtilities`, `CameraKit`).
    static let domainPrefixMap: [String: FlagCategory] = [
        "telephony": .connectivity,
        "camera": .cameraPhotos,
        "audio": .media,
        "siri": .intelligence,
        "intelligence": .intelligence,
        "security": .privacy,
        "accessibility": .accessibility,
        "notification": .notifications,
        "developer": .developer,
        "coredeveloper": .developer,
        "diagnostic": .developer,
    ]

    private static func categoryForDomainPrefix(_ domain: String) -> FlagCategory? {
        for (prefix, category) in domainPrefixMap where domain.hasPrefix(prefix) {
            return category
        }
        return nil
    }

    private static func categoryForNameKeyword(_ name: String) -> FlagCategory? {
        for (keywords, category) in nameKeywordRules {
            if keywords.contains(where: name.contains) {
                return category
            }
        }
        return nil
    }

    /// Ordered keyword rules: the first group with a substring match wins, so
    /// the order mirrors the spec (appearance before spotlight, and so on).
    private static let nameKeywordRules: [(keywords: [String], category: FlagCategory)] = [
        (["solarium", "glass", "liquid", "redesign", "concept", "wallpaper", "icon"], .appearance),
        (["spotlight"], .spotlight),
        (["keyboard", "typing"], .keyboard),
        (["notification"], .notifications),
        (["dock", "homescreen", "pocket", "coversheet", "poster"], .homeLock),
        (["siri", "intelligence"], .intelligence),
        (["developer", "internal", "debug", "diagnostic", "instrument", "profiling"], .developer),
    ]
}
