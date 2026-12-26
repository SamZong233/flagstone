import Foundation

// Pure file logic for FeatureFlags: read the system definitions, merge the
// user's overrides, and write one flag's override back. No backend protocol,
// no kernel, no UI. Fail soft — missing or unreadable files yield empty
// results or `.none`, never a crash.

struct FeatureFlagStore {
    var systemDir: URL
    var overrideDir: URL

    init(
        systemDir: URL = URL(fileURLWithPath: "/System/Library/FeatureFlags/Domain", isDirectory: true),
        overrideDir: URL = URL(fileURLWithPath: "/private/var/preferences/FeatureFlags/Domain", isDirectory: true)
    ) {
        self.systemDir = systemDir
        self.overrideDir = overrideDir
    }

    /// The union of every flag defined under `systemDir` and every flag found
    /// in `overrideDir`. System-defined flags carry their definition merged
    /// with any override; override-only flags (no system definition) are
    /// reconstructed from the override file alone.
    func loadDefinitions() throws -> [Flag] {
        var flags: [Flag] = []
        var seen: Set<String> = []

        for url in domainPlists(in: systemDir) {
            let domain = url.deletingPathExtension().lastPathComponent
            guard let entries = readDomainPlist(at: url) else { continue }
            let overrides = readDomainPlist(at: overrideURL(for: domain)) ?? [:]

            for (name, rawEntry) in entries {
                guard let entry = rawEntry as? [String: Any] else { continue }
                let flag = Flag(
                    domain: domain,
                    name: name,
                    phase: phase(from: entry),
                    disclosureRequired: entry["DisclosureRequired"] != nil,
                    override: overrideState(from: overrides[name])
                )
                flags.append(flag)
                seen.insert(flag.id)
            }
        }

        for url in domainPlists(in: overrideDir) {
            let domain = url.deletingPathExtension().lastPathComponent
            guard let overrides = readDomainPlist(at: url) else { continue }

            for (name, rawEntry) in overrides {
                let id = "\(domain)/\(name)"
                guard !seen.contains(id),
                      let entry = rawEntry as? [String: Any] else { continue }
                let flag = Flag(
                    domain: domain,
                    name: name,
                    phase: .unspecified,
                    disclosureRequired: entry["DisclosureRequired"] != nil,
                    override: overrideState(from: rawEntry)
                )
                flags.append(flag)
                seen.insert(id)
            }
        }

        return flags
    }

    func readOverride(domain: String, name: String) -> OverrideState {
        let overrides = readDomainPlist(at: overrideURL(for: domain)) ?? [:]
        return overrideState(from: overrides[name])
    }

    /// Write (or clear) one flag's override, preserving every other entry in
    /// the domain. `.none` removes the entry; an emptied domain file is deleted.
    func writeOverride(domain: String, name: String, state: OverrideState) throws {
        let url = overrideURL(for: domain)
        var domainEntries = readDomainPlist(at: url) ?? [:]

        switch state {
        case .forcedOn, .forcedOff:
            domainEntries[name] = ["Enabled": state == .forcedOn]
        case .none:
            domainEntries.removeValue(forKey: name)
        }

        guard !domainEntries.isEmpty else {
            try removeFileIfPresent(at: url)
            return
        }

        try ensureOverrideDirExists()
        let data = try PropertyListSerialization.data(
            fromPropertyList: domainEntries,
            format: .binary,
            options: 0
        )
        try data.write(to: url, options: .atomic)
    }

    // MARK: - Entry parsing

    private func phase(from entry: [String: Any]) -> FlagPhase {
        if let enabled = boolValue(entry["Enabled"]) {
            return .toggle(enabled)
        }
        guard let development = entry["DevelopmentPhase"] as? String else {
            return .unspecified
        }
        if development == "FeatureComplete" {
            return .featureComplete
        }
        return .phase(development)
    }

    private func overrideState(from rawEntry: Any?) -> OverrideState {
        guard let entry = rawEntry as? [String: Any],
              let enabled = boolValue(entry["Enabled"]) else {
            return .none
        }
        return enabled ? .forcedOn : .forcedOff
    }

    /// A value only counts as a boolean toggle when it is a genuine `CFBoolean`.
    /// `as? Bool` on an `NSNumber` is lenient and would accept an integer 0/1.
    private func boolValue(_ value: Any?) -> Bool? {
        guard let number = value as? NSNumber,
              CFGetTypeID(number) == CFBooleanGetTypeID() else {
            return nil
        }
        return number.boolValue
    }

    // MARK: - Files

    private func overrideURL(for domain: String) -> URL {
        overrideDir.appendingPathComponent("\(domain).plist")
    }

    private func domainPlists(in directory: URL) -> [URL] {
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return contents.filter { $0.pathExtension == "plist" }
    }

    private func readDomainPlist(at url: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: url),
              let object = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let dictionary = object as? [String: Any] else {
            return nil
        }
        return dictionary
    }

    private func ensureOverrideDirExists() throws {
        try FileManager.default.createDirectory(at: overrideDir, withIntermediateDirectories: true)
    }

    private func removeFileIfPresent(at url: URL) throws {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }
}
