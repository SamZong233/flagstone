import Foundation

/// In-memory backend used in the Simulator and SwiftUI previews. It needs no
/// exploit: the whole UI runs against a realistic sample of iOS 26 feature
/// flags held in memory, and an override is just a mutation of that array.
final class PreviewBackend: FlagBackend {
    let name = "Preview"
    let canWrite = true

    private var flags: [Flag]

    init() {
        flags = PreviewBackend.seed
    }

    func loadFlags() throws -> [Flag] {
        flags
    }

    func prepareAccess(progress: @escaping (String) -> Void) async -> AccessState {
        .ready
    }

    func setOverride(domain: String, name: String, state: OverrideState) throws {
        if let index = flags.firstIndex(where: { $0.domain == domain && $0.name == name }) {
            flags[index].override = state
            return
        }
        flags.append(
            Flag(domain: domain, name: name, phase: .unspecified, disclosureRequired: false, override: state)
        )
    }
}

private extension PreviewBackend {
    static func flag(_ domain: String, _ name: String, _ phase: FlagPhase,
                     disclosure: Bool = false, override: OverrideState = .none) -> Flag {
        Flag(domain: domain, name: name, phase: phase, disclosureRequired: disclosure, override: override)
    }

    /// ~40 sample flags spanning every `FlagCategory`. Names mirror the shape of
    /// real iOS 26 ("Solarium"/Liquid Glass era) flags; categories follow from
    /// `FlagClassifier` (domain table first, then name keyword, then fallback).
    static let seed: [Flag] = [
        // Appearance & Liquid Glass (UIKit / SwiftUI / IconServices).
        flag("IconServices", "EnhancedGlass", .featureComplete),
        flag("IconServices", "SolariumCornerRadius", .featureComplete),
        flag("SwiftUI", "Solarium", .featureComplete),
        flag("UIKit", "solarium_split_keyboard", .featureComplete),
        flag("UIKit", "ucb_redesign", .toggle(true), override: .forcedOn),
        flag("UIKit", "liquid_glass_tabbar", .toggle(false)),

        // Home & Lock Screen (SpringBoard).
        flag("SpringBoard", "SolariumElasticHUD", .featureComplete, disclosure: true),
        flag("SpringBoard", "SolariumPosters", .featureComplete, override: .forcedOn),
        flag("SpringBoard", "CoverSheetSpotlightPullDown", .featureComplete),
        flag("SpringBoard", "DockLiquidGlass", .toggle(false)),

        // Spotlight & Search.
        flag("Spotlight", "SpotlightKnowledge", .featureComplete),
        flag("AppStoreDaemon", "ArcadeInSpotlight", .toggle(true)),
        flag("Spotlight", "SemanticSearch", .phase("InProgress")),

        // Notifications.
        flag("UserNotifications", "PrioritizedNotifications", .toggle(true)),
        flag("UserNotifications", "NotificationSummarySolarium", .featureComplete, disclosure: true),

        // Camera & Photos.
        flag("Camera", "CameraCaptureButtonHaptics", .toggle(true)),
        flag("Photos", "PhotosCleanUp", .featureComplete, disclosure: true),
        flag("Photos", "MemoriesIntelligence", .toggle(false)),

        // Messaging (Messages / Sharing).
        flag("Sharing", "ShareSheetSolarium", .featureComplete),
        flag("Messages", "MessagesSolariumComposer", .featureComplete),
        flag("Messages", "InlineReactionsRedesign", .toggle(true)),
        flag("Sharing", "AirDropContactPoster", .toggle(false)),

        // Media & Audio.
        flag("MediaPlayer", "NowPlayingSolarium", .featureComplete),
        flag("AudioToolbox", "SpatialAudioDefault", .toggle(true)),
        flag("AppleMediaServices", "LosslessStreaming", .toggle(false)),

        // Intelligence & Siri.
        flag("AppleIntelligence", "WritingToolsInline", .featureComplete, disclosure: true, override: .forcedOn),
        flag("SiriKit", "SiriSolariumGlow", .toggle(true)),
        flag("Intelligence", "GenmojiExpanded", .toggle(false)),

        // Privacy & Security.
        flag("Privacy", "AppPrivacyReport", .toggle(true)),
        flag("Passwords", "PasswordsSharedGroups", .featureComplete),
        flag("SecurityServices", "LockdownModeExpansion", .toggle(false)),

        // Networking (Telephony / WiFi / IDS).
        flag("WiFi", "WiFi7Support", .toggle(true), override: .forcedOff),
        flag("CoreTelephony", "SatelliteMessaging", .featureComplete),
        flag("IDS", "RCSUniversalProfile2", .toggle(false)),

        // Keyboard & Input (domain not in the table, matched by name keyword).
        flag("TextInput", "PredictiveTypingInline", .toggle(true)),
        flag("Keyboards", "KeyboardDictationInline", .featureComplete),

        // Accessibility.
        flag("AccessibilitySettings", "VoiceOverSolarium", .featureComplete),
        flag("Accessibility", "MusicHaptics", .toggle(true)),

        // Developer & Internal.
        flag("Developer", "InternalUIDebugOverlay", .toggle(false)),
        flag("CoreDeveloperTools", "InternalDiagnosticsMenu", .phase("Internal")),

        // System & Other (fallback).
        flag("BackBoardd", "DisplayColorBalance", .toggle(true)),
        flag("PowerUI", "AdaptiveCharging2", .featureComplete),
    ]
}
