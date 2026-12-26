import Foundation

/// Device backend for Terminus hardware. It reads the real on-device flag
/// definitions and overrides through `FeatureFlagStore`, but the override
/// *write* path is deliberately not wired — see `setOverride` and
/// `docs/DEVICE.md`. Until a write path is verified on hardware, `canWrite`
/// stays `false` and the backend is read-only.
final class DeviceBackend: FlagBackend {
    let machine: String
    let build: String
    let isProfiledTarget: Bool

    /// The exact machine/build pairs the Terminus write research is profiled
    /// against. Anything else fails closed in `prepareAccess`.
    private static let profiledTargets: [(machine: String, build: String)] = [
        ("iPhone19,2", "24A446"),
        ("iPhone19,4", "24A94425"),
    ]

    init(machine: String, build: String) {
        self.machine = machine
        self.build = build
        self.isProfiledTarget = DeviceBackend.profiledTargets.contains {
            $0.machine == machine && $0.build == build
        }
    }

    var name: String {
        isProfiledTarget ? "Terminus · \(machine)" : "Device (read-only)"
    }

    let canWrite = false  // write path gated until verified on hardware; see docs/DEVICE.md

    func loadFlags() throws -> [Flag] {
        try FeatureFlagStore().loadDefinitions()
    }

    func prepareAccess(progress: @escaping (String) -> Void) async -> AccessState {
        guard isProfiledTarget else {
            return .unsupported("\(machine)/\(build) is not a profiled Terminus target.")
        }
        progress("Matched profiled Terminus target \(machine)/\(build).")
        progress("KRW and sandbox tokens available; override write still gated.")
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
