import SwiftUI

/// One flag in full: its definition, the predicted effective value, and the
/// Force On / Force Off / Use Default control that writes an override.
struct FlagDetailView: View {
    let flag: Flag
    @EnvironmentObject private var state: FlagState
    @State private var chosenOverride: OverrideState

    init(flag: Flag) {
        self.flag = flag
        _chosenOverride = State(initialValue: flag.override)
    }

    var body: some View {
        Form {
            Section("Definition") {
                LabeledContent("Domain", value: flag.domain)
                LabeledContent("Name", value: flag.name)
                LabeledContent("Declared value", value: enabledText(flag.declaredEnabled))
                LabeledContent("Phase", value: phaseText)
                if flag.disclosureRequired {
                    Label("Disclosure required for this flag to take effect.",
                          systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Effective (predicted)") {
                LabeledContent("Predicted", value: enabledText(predictedEnabled))
            }

            Section("Override") {
                Picker("Override", selection: $chosenOverride) {
                    Text("Force On").tag(OverrideState.forcedOn)
                    Text("Force Off").tag(OverrideState.forcedOff)
                    Text("Use Default").tag(OverrideState.none)
                }
                .pickerStyle(.segmented)
                .disabled(!state.canWrite)

                if !state.canWrite {
                    Text("This backend is read-only; the override can't be written here.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if overrideMayBeIgnored {
                    Text("This flag is shipped or disclosure-gated; the override may be ignored.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(flag.name)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: chosenOverride) { _, newValue in
            state.setOverride(flag.domain, flag.name, newValue)
        }
    }

    // MARK: - Derived text

    private var predictedEnabled: Bool? {
        switch chosenOverride {
        case .forcedOn: return true
        case .forcedOff: return false
        case .none: return flag.declaredEnabled
        }
    }

    private func enabledText(_ value: Bool?) -> String {
        switch value {
        case .some(true): return "On"
        case .some(false): return "Off"
        case .none: return "Unspecified"
        }
    }

    private var phaseText: String {
        switch flag.phase {
        case .toggle: return "Toggle"
        case .featureComplete: return "FeatureComplete"
        case .phase(let string): return string
        case .unspecified: return "Unspecified"
        }
    }

    private var overrideMayBeIgnored: Bool {
        flag.disclosureRequired || flag.phase == .featureComplete
    }
}
