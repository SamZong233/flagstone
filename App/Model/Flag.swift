import Foundation

// Core, backend-agnostic model types. These are the contract every Flagstone
// module shares; do not add kernel, plist, or UIKit/SwiftUI types here.

/// How a flag's value is declared in its system-definition plist entry.
enum FlagPhase: Equatable {
    /// The entry carries a real `Enabled` boolean — a genuine toggle.
    case toggle(Bool)
    /// `DevelopmentPhase = FeatureComplete`: shipped, treated as on, no toggle.
    case featureComplete
    /// Some other `DevelopmentPhase` string (e.g. in-progress).
    case phase(String)
    /// Neither `Enabled` nor `DevelopmentPhase` is present.
    case unspecified
}

/// The override recorded for a flag in
/// `/private/var/preferences/FeatureFlags/Domain/<Domain>.plist`.
enum OverrideState: Equatable {
    /// No override — the flag inherits its definition.
    case none
    case forcedOn
    case forcedOff

    var enabledValue: Bool? {
        switch self {
        case .forcedOn: return true
        case .forcedOff: return false
        case .none: return nil
        }
    }
}

/// One feature flag: identity, declared default, and any override.
struct Flag: Identifiable, Equatable {
    let domain: String
    let name: String
    let phase: FlagPhase
    /// The definition carries a `DisclosureRequired` key: an override may be
    /// gated further by the system even when written.
    let disclosureRequired: Bool
    var override: OverrideState

    var id: String { "\(domain)/\(name)" }

    /// Value declared by the system before any override, when knowable.
    var declaredEnabled: Bool? {
        switch phase {
        case .toggle(let value): return value
        case .featureComplete: return true
        case .phase, .unspecified: return nil
        }
    }

    /// Predicted effective value *if* the system honours the override as
    /// written. A prediction from the plists, never a live reading of the
    /// feature's real state.
    var predictedEnabled: Bool? {
        override.enabledValue ?? declaredEnabled
    }

    var isForced: Bool { override != .none }
}

/// Top-level grouping shown in the UI. A flag maps to exactly one category via
/// `FlagClassifier`; `.system` is the fallback.
enum FlagCategory: String, CaseIterable, Identifiable {
    case appearance
    case homeLock
    case spotlight
    case notifications
    case cameraPhotos
    case messaging
    case media
    case intelligence
    case privacy
    case connectivity
    case keyboard
    case accessibility
    case developer
    case system

    var id: String { rawValue }

    /// Display order (appearance first, catch-all last).
    var sortIndex: Int { FlagCategory.allCases.firstIndex(of: self) ?? 0 }

    var title: String {
        switch self {
        case .appearance: return "Appearance & Liquid Glass"
        case .homeLock: return "Home & Lock Screen"
        case .spotlight: return "Spotlight & Search"
        case .notifications: return "Notifications"
        case .cameraPhotos: return "Camera & Photos"
        case .messaging: return "Messaging"
        case .media: return "Media & Audio"
        case .intelligence: return "Intelligence & Siri"
        case .privacy: return "Privacy & Security"
        case .connectivity: return "Networking"
        case .keyboard: return "Keyboard & Input"
        case .accessibility: return "Accessibility"
        case .developer: return "Developer & Internal"
        case .system: return "System & Other"
        }
    }

    /// SF Symbol for the category header/row.
    var symbolName: String {
        switch self {
        case .appearance: return "paintbrush"
        case .homeLock: return "house"
        case .spotlight: return "magnifyingglass"
        case .notifications: return "bell"
        case .cameraPhotos: return "camera"
        case .messaging: return "message"
        case .media: return "play.circle"
        case .intelligence: return "sparkles"
        case .privacy: return "lock.shield"
        case .connectivity: return "wifi"
        case .keyboard: return "keyboard"
        case .accessibility: return "accessibility"
        case .developer: return "hammer"
        case .system: return "gearshape"
        }
    }
}
