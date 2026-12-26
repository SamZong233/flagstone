import SwiftUI

/// The top of the app: a category list with search, a "forced only" filter, an
/// access/status banner, and an entry point for adding a custom override.
struct RootView: View {
    @EnvironmentObject private var state: FlagState
    @State private var showingAddSheet = false

    var body: some View {
        NavigationStack {
            List {
                if showBanner {
                    Section {
                        accessBanner
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }

                Section("Categories") {
                    ForEach(state.nonEmptyCategories()) { category in
                        NavigationLink(value: category) {
                            categoryRow(category)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Flagstone")
            .navigationDestination(for: FlagCategory.self) { category in
                CategoryView(category: category)
            }
            .searchable(text: $state.search)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Toggle(isOn: $state.forcedOnly) {
                        Label("Forced only", systemImage: "line.3.horizontal.decrease.circle")
                    }
                    .toggleStyle(.button)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddSheet = true
                    } label: {
                        Label("Add Flag", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddSheet) {
                AddFlagSheet()
                    .environmentObject(state)
            }
            .alert("Something went wrong", isPresented: errorAlertBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(state.errorMessage ?? "")
            }
            .onAppear { state.load() }
        }
    }

    // MARK: - Category row

    @ViewBuilder
    private func categoryRow(_ category: FlagCategory) -> some View {
        let flags = state.flags(in: category)
        let forcedCount = flags.filter(\.isForced).count

        HStack {
            Label(category.title, systemImage: category.symbolName)
            Spacer()
            if forcedCount > 0 {
                Text("\(forcedCount) forced")
                    .font(.caption)
                    .foregroundStyle(.tint)
            }
            Text("\(flags.count)")
                .font(.body)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Access banner

    private var showBanner: Bool {
        !state.canWrite || state.access != .ready
    }

    @ViewBuilder
    private var accessBanner: some View {
        GlassEffectContainer {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Image(systemName: bannerSymbol)
                        .font(.title3)
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(state.backendName)
                            .font(.headline)
                        Text(accessDescription)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }

                if !state.canWrite {
                    Text("Viewing flags; changes can't be applied on this device yet.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                switch state.access {
                case .idle, .failed:
                    Button(state.canWrite ? "Prepare Access" : "Check Access") {
                        Task { await state.prepareAccess() }
                    }
                    .buttonStyle(.borderedProminent)
                case .preparing:
                    ProgressView()
                        .controlSize(.small)
                case .ready, .unsupported:
                    EmptyView()
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: .rect(cornerRadius: 18))
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
    }

    private var bannerSymbol: String {
        switch state.access {
        case .idle: return "lock"
        case .preparing: return "hourglass"
        case .ready: return "checkmark.seal"
        case .unsupported: return "exclamationmark.triangle"
        case .failed: return "xmark.octagon"
        }
    }

    private var accessDescription: String {
        switch state.access {
        case .idle: return state.canWrite ? "Access not prepared." : "Read-only device."
        case .preparing(let line): return line
        case .ready: return state.canWrite ? "Ready to write overrides." : "Read-only device."
        case .unsupported(let reason): return reason
        case .failed(let reason): return reason
        }
    }

    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { state.errorMessage != nil },
            set: { presented in if !presented { state.errorMessage = nil } }
        )
    }
}
