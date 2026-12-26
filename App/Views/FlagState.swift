import SwiftUI

/// Observable store that stands between the SwiftUI views and a `FlagBackend`.
/// Owns the grouped flag cache, the access state, and the search / filter UI
/// state. The views never touch a backend directly; they go through here.
@MainActor
final class FlagState: ObservableObject {
    private let backend: FlagBackend

    @Published var grouped: [FlagCategory: [Flag]] = [:]
    @Published var access: AccessState
    @Published var search: String = ""
    @Published var forcedOnly: Bool = false
    @Published var errorMessage: String?

    init(backend: FlagBackend) {
        self.backend = backend
        // A writable backend is ready to use; a read-only one starts idle and
        // may offer a Prepare Access step.
        self.access = backend.canWrite ? .ready : .idle
    }

    var canWrite: Bool { backend.canWrite }
    var backendName: String { backend.name }

    /// Load every flag, grouped and sorted by category, into the cache.
    func load() {
        do {
            grouped = try backend.loadGrouped()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private var prepareToken = 0
    private var preparing = false

    /// Run the backend's write-access preparation, reflecting each progress
    /// line as it arrives. Each run holds a token and an in-flight flag so a
    /// late progress line can't revert the settled final state.
    func prepareAccess() async {
        prepareToken &+= 1
        let token = prepareToken
        preparing = true
        let result = await backend.prepareAccess { [weak self] line in
            Task { @MainActor in
                guard let self, token == self.prepareToken, self.preparing else { return }
                self.access = .preparing(line)
            }
        }
        guard token == prepareToken else { return }
        preparing = false
        access = result
    }

    /// Write one flag's override through the backend, then mirror the change in
    /// the local cache so the UI updates without a full reload.
    func setOverride(_ domain: String, _ name: String, _ state: OverrideState) {
        do {
            try backend.setOverride(domain: domain, name: name, state: state)
            applyOverrideLocally(domain: domain, name: name, state: state)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Add an override for a flag that may not be in the catalog, then refresh.
    /// If the backend still doesn't surface it, insert it into the cache so the
    /// user sees what they just added.
    func addCustomFlag(domain: String, name: String, state: OverrideState) {
        setOverride(domain, name, state)
        guard errorMessage == nil else { return }
        load()
        insertIfMissing(domain: domain, name: name, state: state)
    }

    /// The flags of one category after the search and "forced only" filters.
    func flags(in category: FlagCategory) -> [Flag] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return (grouped[category] ?? []).filter { flag in
            if forcedOnly && !flag.isForced { return false }
            if query.isEmpty { return true }
            return flag.name.localizedCaseInsensitiveContains(query)
                || flag.domain.localizedCaseInsensitiveContains(query)
        }
    }

    /// Categories that still hold at least one flag after filtering, in display
    /// order.
    func nonEmptyCategories() -> [FlagCategory] {
        FlagCategory.allCases
            .filter { !flags(in: $0).isEmpty }
            .sorted { $0.sortIndex < $1.sortIndex }
    }

    // MARK: - Cache maintenance

    private func applyOverrideLocally(domain: String, name: String, state: OverrideState) {
        let flagID = "\(domain)/\(name)"
        for category in grouped.keys {
            guard let index = grouped[category]?.firstIndex(where: { $0.id == flagID }) else { continue }
            grouped[category]?[index].override = state
            return
        }
    }

    private func insertIfMissing(domain: String, name: String, state: OverrideState) {
        let flagID = "\(domain)/\(name)"
        let present = grouped.values.contains { flags in flags.contains { $0.id == flagID } }
        guard !present else { return }

        let flag = Flag(domain: domain,
                        name: name,
                        phase: .unspecified,
                        disclosureRequired: false,
                        override: state)
        let category = FlagClassifier.category(for: flag)
        grouped[category, default: []].append(flag)
        grouped[category]?.sort {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }
}
