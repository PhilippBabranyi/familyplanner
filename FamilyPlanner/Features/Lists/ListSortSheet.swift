import SwiftUI

/// What the AI proposes for a list. Nothing is saved until "Übernehmen".
struct ListSortSheet: View {
    let sections: [ListSortPreviewSection]
    let mergeCount: Int
    let apply: () -> Void
    let cancel: () -> Void

    private var mergeText: String {
        mergeCount == 1 ? "1 Doppeltes wird zusammengefasst" : "\(mergeCount) Doppelte werden zusammengefasst"
    }

    var body: some View {
        NavigationStack {
            List {
                if mergeCount > 0 {
                    Section {
                        Label(mergeText, systemImage: "arrow.triangle.merge")
                        .accessibilityIdentifier("sort-merges")
                    }
                }
                ForEach(sections) { section in
                    Section(section.title) {
                        ForEach(Array(section.names.enumerated()), id: \.offset) { _, name in Text(name) }
                    }
                }
            }
            .accessibilityIdentifier("screen-list-sort")
            .softFormStyle()
            .navigationTitle("Vorschlag")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen", action: cancel).accessibilityIdentifier("sort-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Übernehmen", action: apply).accessibilityIdentifier("sort-apply")
                }
            }
        }
        .presentationDetents([.large])
    }
}
