import Foundation

// The single surface that touches kernel / override state. Swift views talk to
// a `FlagBackend`; they never read or write plists or kernel memory directly.
// The Simulator always gets `PreviewBackend`, so the whole UI runs without any
// exploit.

/// Progress of preparing write access.
enum AccessState: Equatable {
    case idle
    case preparing(String)   // latest progress line
    case ready
    case unsupported(String) // this device/build is not a profiled target
    case failed(String)

    var isReady: Bool { self == .ready }
}

/// Errors a backend can surface to the UI.
enum FlagBackendError: LocalizedError {
    case notReady
    case readOnly
    case writeFailed(String)
    case accessFailed(String)

    var errorDescription: String? {
        switch self {
        case .notReady: return "Access is not ready yet."
        case .readOnly: return "This backend cannot write overrides."
        case .writeFailed(let why): return "Could not write the override: \(why)"
        case .accessFailed(let why): return "Could not prepare access: \(why)"
        }
    }
}

/// Backend contract. One concrete type per environment:
/// `PreviewBackend` (Simulator, in-memory) and the device backend
/// (Terminus KRW + override write), selected by `DeviceGate`.
protocol FlagBackend: AnyObject {
    /// Label for the active backend, e.g. "Preview" or "Terminus · iPhone19,2".
    var name: String { get }

    /// Whether this backend can write overrides right now.
    var canWrite: Bool { get }

    /// Load every flag definition merged with its current override.
    /// Reads `/System/Library/FeatureFlags/Domain` + the override directory.
    func loadFlags() throws -> [Flag]

    /// Prepare write access. No-op (returns `.ready`) for Preview. On device
    /// this runs the KRW/token path and reports progress lines as it goes.
    func prepareAccess(progress: @escaping (String) -> Void) async -> AccessState

    /// Set one flag's override. `.forcedOn`/`.forcedOff` write that flag's
    /// `Enabled` key; `.none` removes the override entry. Every other entry in
    /// the domain is preserved. Throws `FlagBackendError` on failure.
    func setOverride(domain: String, name: String, state: OverrideState) throws
}

extension FlagBackend {
    /// Convenience: load flags grouped and sorted by category, then by name.
    func loadGrouped() throws -> [FlagCategory: [Flag]] {
        let flags = try loadFlags()
        var grouped: [FlagCategory: [Flag]] = [:]
        for flag in flags {
            grouped[FlagClassifier.category(for: flag), default: []].append(flag)
        }
        for key in grouped.keys {
            grouped[key]?.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        return grouped
    }
}
