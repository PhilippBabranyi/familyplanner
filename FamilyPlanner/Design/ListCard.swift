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

/// A heading of a list with the number of entries; a tap folds it. Used by the entries of a list and by the archive.
struct FoldHeader: View {
    let title: String
    let id: String
    let count: Int
    let folded: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 6) {
                Text(title.uppercased())
                    .font(.system(size: 12, weight: .bold))
                    .tracking(1.2)
                Text("· \(count)")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Image(systemName: folded ? "chevron.right" : "chevron.down")
                    .font(.system(size: 12, weight: .bold))
            }
            .foregroundStyle(Theme.muted)
            .padding(.horizontal, 8)
            .frame(minHeight: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityLabel("\(title), \(count), \(folded ? "ausklappen" : "einklappen")")
    }
}

/// A small button of a list: icon and a short word, two of them side by side.
struct ListActionButton: View {
    let title: String
    let systemImage: String
    let id: String
    var isDisabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Theme.surface, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .accessibilityIdentifier(id)
    }
}
