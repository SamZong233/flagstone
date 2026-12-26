import Foundation
import Darwin

/// Picks the backend for the current environment. The Simulator has no kernel
/// to talk to, so it always gets `PreviewBackend`; a real device is handed to
/// `DeviceBackend`, which matches it against the profiled Terminus targets
/// before any device path runs.
enum DeviceGate {
    static func makeBackend() -> FlagBackend {
        #if targetEnvironment(simulator)
        return PreviewBackend()
        #else
        let machine = sysctlString("hw.machine") ?? "unknown"
        let build = sysctlString("kern.osversion") ?? "unknown"
        return DeviceBackend(machine: machine, build: build)
        #endif
    }

    /// Read a sysctl value stored as a C string (e.g. `hw.machine`,
    /// `kern.osversion`). First call sizes the buffer, the second fills it.
    /// Returns `nil` if the key is absent or empty.
    static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }

        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }

        return String(cString: buffer)
    }
}
