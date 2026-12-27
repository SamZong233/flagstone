import Foundation

/// Device backend for Terminus hardware (the iOS 27 range, build major 24+).
/// The earlier iOS 26 / DarkSword wave is out of scope and fails closed.
///
/// A sandboxed app cannot see `/System/Library/FeatureFlags` or
/// `/private/var/preferences/FeatureFlags` on its own. `prepareAccess` runs the
/// Terminus engine (`FSTerminusPrepareRead`): it issues read-write
/// sandbox-extension tokens for those two directories and consumes them, then
/// tears the kernel session down. After that the pure-file `FeatureFlagStore`
/// reads the real on-device catalog — hundreds of real flags, not a seed.
///
/// The override *write* path stays gated. Writing into the root-owned override
/// directory needs a DAC bypass (an APFS directory-ownership change); that
/// helper reads wrong filedesc/vnode offsets on `iPhone19,2/24A446`, and a
/// wrong kernel target can brick the device. Until it is patchfound offline and
/// verified on hardware, `canWrite` stays `false` and `setOverride` fails
/// closed. See `docs/DEVICE.md`.
final class DeviceBackend: FlagBackend {
    let machine: String
    let build: String
    let isTerminusEra: Bool

    /// iOS 27 carries build major 24 (26.x is 23). Below that is the DarkSword
    /// wave and out of scope.
    private static let terminusBuildMajor = 24

    init(machine: String, build: String) {
        self.machine = machine
        self.build = build
        self.isTerminusEra = (DeviceBackend.buildMajor(build) ?? 0) >= DeviceBackend.terminusBuildMajor
    }

    /// Leading integer of a build string, e.g. `"24A446"` → `24`. `nil` if the
    /// build does not start with a digit.
    private static func buildMajor(_ build: String) -> Int? {
        let digits = build.prefix { $0.isNumber }
        return Int(digits)
    }

    var name: String {
        FSTerminusName(machine, build) + " · read-only"
    }

    let canWrite = false  // write path gated: A20 APFS-ownership blocker; see docs/DEVICE.md

    func loadFlags() throws -> [Flag] {
        try FeatureFlagStore().loadDefinitions()
    }

    func prepareAccess(progress: @escaping (String) -> Void) async -> AccessState {
        guard isTerminusEra else {
            return .unsupported("\(machine)/\(build) is outside the iOS 27 Terminus range.")
        }
        // The exploit, kernelcache fetch, and token issue are heavy and
        // blocking; run them off the main actor and funnel progress back.
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let status = FSTerminusPrepareRead { line in
                    DispatchQueue.main.async { progress(line) }
                }
                if status == 0 {
                    continuation.resume(returning: .ready)
                } else {
                    continuation.resume(returning: .failed(FSTerminusLastError()))
                }
            }
        }
    }

    func setOverride(domain: String, name: String, state: OverrideState) throws {
        // Reading works once prepareAccess opened the sandbox. Writing an
        // override into the root-owned override directory additionally needs an
        // APFS directory-ownership change, whose helper is not verified on
        // iPhone19,2/24A446. The write path stays closed until that is
        // patchfound offline and confirmed on hardware. Never invent or call a
        // kernel write here.
        throw FlagBackendError.readOnly
    }
}
