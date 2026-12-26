import SwiftUI

/// One flag in a list: name and domain on the leading edge, a state chip on the
/// trailing edge. Taps open the detail view.
struct FlagRow: View {
    let flag: Flag

    var body: some View {
        NavigationLink {
            FlagDetailView(flag: flag)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(flag.name)
                        .font(.headline)
                    Text(flag.domain)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                StateChip(flag: flag)
            }
        }
    }
}

/// The trailing chip: the predicted state when the flag is untouched, or the
/// forced state (tinted) when an override is set.
private struct StateChip: View {
    let flag: Flag

    var body: some View {
        Text(label)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .foregroundStyle(flag.isForced ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
            .background(flag.isForced ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary), in: Capsule())
    }

    private var label: String {
        switch flag.override {
        case .forcedOn: return "Forced On"
        case .forcedOff: return "Forced Off"
        case .none:
            switch flag.predictedEnabled {
            case .some(true): return "On"
            case .some(false): return "Off"
            case .none: return "Default"
            }
        }
    }
}
