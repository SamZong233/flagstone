import Foundation

/// Device backend for Terminus hardware. The scope is the iOS 27 range that
/// Terminus covers; the earlier iOS 26 / DarkSword wave is out of scope and
/// fails closed. Reading flag definitions and overrides through
/// `FeatureFlagStore` is admitted across that range; the override *write* path
/// is a kernel operation and stays gated to exact, verified build profiles —
/// see `setOverride` and `docs/DEVICE.md`. Until a write path is verified on
/// hardware, `canWrite` stays `false` and the backend is read-only everywhere.
final class DeviceBackend: FlagBackend {
    let machine: String
    let build: String
    let isTerminusEra: Bool
    let isProfiledTarget: Bool

    /// iOS 27 carries build major 24 (26.x is 23). Terminus is the iOS 27-era
    /// path; anything below is the DarkSword wave and out of scope.
    private static let terminusBuildMajor = 24

    /// The exact machine/build pairs the Terminus *write* research is profiled
    /// against. Reading is open across the Terminus era; writing is not —
    /// a wrong kernel offset on an unverified build can brick the device, so
    /// the write path admits only these until each is verified on hardware.
    private static let profiledTargets: [(machine: String, build: String)] = [
        ("iPhone19,2", "24A446"),
        ("iPhone19,4", "24A94425"),
    ]

    init(machine: String, build: String) {
        self.machine = machine
        self.build = build
        self.isTerminusEra = (DeviceBackend.buildMajor(build) ?? 0) >= DeviceBackend.terminusBuildMajor
        self.isProfiledTarget = DeviceBackend.profiledTargets.contains {
            $0.machine == machine && $0.build == build
        }
    }

    /// Leading integer of a build string, e.g. `"24A446"` → `24`. `nil` if the
    /// build does not start with a digit.
    private static func buildMajor(_ build: String) -> Int? {
        let digits = build.prefix { $0.isNumber }
        return Int(digits)
    }

    var name: String {
        isProfiledTarget ? "Terminus · \(machine)" : "Device (read-only)"
    }

    let canWrite = false  // write path gated until verified on hardware; see docs/DEVICE.md

    func loadFlags() throws -> [Flag] {
        try FeatureFlagStore().loadDefinitions()
    }

    func prepareAccess(progress: @escaping (String) -> Void) async -> AccessState {
        guard isTerminusEra else {
            return .unsupported("\(machine)/\(build) is outside the iOS 27 Terminus range.")
        }
        if isProfiledTarget {
            progress("Matched profiled Terminus target \(machine)/\(build).")
            progress("KRW and sandbox tokens available; override write still gated.")
        } else {
            progress("iOS 27 Terminus range — reading flags.")
            progress("\(machine)/\(build) has no verified write profile; read-only.")
        }
        return .ready
    }

    func setOverride(domain: String, name: String, state: OverrideState) throws {
        // DEVICE TODO: wire the override write. Two candidate paths in docs/DEVICE.md:
        //   A: fix the apfs_own chown offsets for 24A446 — correct the filedesc/vnode
        //      walk offsets and XPAC-strip each kread in the walk.
        //   B: temporary-root via a bounded ucred patch reusing Terminus's working
        //      proc->ucred walk: zero cr_uid with the MTE-safe carrier, write the
        //      override file through normal VFS, then restore cr_uid.
        // Neither is wired until verified on hardware, so canWrite stays false.
        // Do NOT invent or call any kernel API here.
        throw FlagBackendError.readOnly
    }
}
