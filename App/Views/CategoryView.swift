import SwiftUI

/// Every flag in one category, after the active search and filter.
struct CategoryView: View {
    let category: FlagCategory
    @EnvironmentObject private var state: FlagState

    var body: some View {
        List {
            ForEach(state.flags(in: category)) { flag in
                FlagRow(flag: flag)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
