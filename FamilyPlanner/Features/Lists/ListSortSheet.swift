import SwiftUI

/// What the AI proposes for a list. Nothing is saved until "Übernehmen".
struct ListSortSheet: View {
    let sections: [ListSortPreviewSection]
    let mergeCount: Int
    let apply: () -> Void
    let cancel: () -> Void

    private var mergeText: String {
        mergeCount == 1
            ? tr("1 Doppeltes wird zusammengefasst", "1 duplicate will be merged")
            : "\(mergeCount) \(tr("Doppelte werden zusammengefasst", "duplicates will be merged"))"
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
                    Section(ListHeading.display(section.title)) {
                        ForEach(Array(section.names.enumerated()), id: \.offset) { _, name in Text(name) }
                    }
                }
            }
            .accessibilityIdentifier("screen-list-sort")
            .softFormStyle()
            .navigationTitle(tr("Vorschlag", "Proposal"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Abbrechen", "Cancel"), action: cancel).accessibilityIdentifier("sort-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Übernehmen", "Apply"), action: apply).accessibilityIdentifier("sort-apply")
                }
            }
        }
        .presentationDetents([.large])
    }
}
