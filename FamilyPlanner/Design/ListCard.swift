import SwiftUI

extension View {
    /// A row of a screen's list without the look of a table row: no background, no line, the screen's side margins.
    func listCard(top: CGFloat = 0) -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: top, leading: 20, bottom: 0, trailing: 20))
    }

    /// Every screen scrolls through the system's own list, so that scrolling, pulling to refresh and swiping an
    /// entry to the left behave like everywhere else on the phone. Only the look is ours.
    func screenList(spacing: CGFloat = 10) -> some View {
        listStyle(.plain)
            .scrollContentBackground(.hidden)
            .listRowSpacing(spacing)
            .scrollIndicators(.hidden)
    }

    /// Space below the last row so that the menu bar does not cover it.
    func listEnd() -> some View {
        Color.clear.frame(height: 100).listCard()
    }
}

/// The red button that appears when an entry is swiped to the left. `onDelete` only asks; the confirmation follows.
struct SwipeDeleteAction: View {
    let onDelete: () -> Void

    var body: some View {
        Button(action: onDelete) { Label("Löschen", systemImage: "trash") }
            .tint(.red)
    }
}
