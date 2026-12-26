import SwiftUI

/// Add an override for any flag, including one that isn't in the catalog.
struct AddFlagSheet: View {
    @EnvironmentObject private var state: FlagState
    @Environment(\.dismiss) private var dismiss

    @State private var domain = ""
    @State private var name = ""
    @State private var initialState: OverrideState = .forcedOn

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Domain", text: $domain)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Flag name", text: $name)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section {
                    Picker("Initial value", selection: $initialState) {
                        Text("Force On").tag(OverrideState.forcedOn)
                        Text("Force Off").tag(OverrideState.forcedOff)
                    }
                    .pickerStyle(.segmented)
                    .disabled(!state.canWrite)
                } footer: {
                    Text(state.canWrite
                         ? "You can override a flag that isn't in the catalog."
                         : "This device is read-only; overrides can't be written here.")
                }
            }
            .navigationTitle("Add Override")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        state.addCustomFlag(domain: trimmedDomain,
                                            name: trimmedName,
                                            state: initialState)
                        dismiss()
                    }
                    .disabled(!isValid)
                }
            }
        }
    }

    private var trimmedDomain: String {
        domain.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isValid: Bool {
        state.canWrite && !trimmedDomain.isEmpty && !trimmedName.isEmpty
    }
}
