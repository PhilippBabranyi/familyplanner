import SwiftUI

extension View {
    /// A row of a screen's list without the look of a table row: no background, no line, the screen's side margins.
    func listCard(top: CGFloat = 0) -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(
                top: top, leading: BottomBar.margin, bottom: 0, trailing: BottomBar.margin
            ))
    }

    /// A row that is a piece of a card together with its neighbours: round corners only at the first and the last one,
    /// a fine line in between.
    func cardPiece(
        isFirst: Bool, isLast: Bool, lineInset: CGFloat = EntryRowSize.leading, fill: Color = Theme.surface
    ) -> some View {
        let top = isFirst ? Theme.cornerRadius : 0, bottom = isLast ? Theme.cornerRadius : 0
        return padding(.horizontal, 16)
            .background(fill, in: UnevenRoundedRectangle(
                topLeadingRadius: top, bottomLeadingRadius: bottom, bottomTrailingRadius: bottom,
                topTrailingRadius: top, style: .continuous
            ))
            .overlay(alignment: .top) {
                if !isFirst {
                    Rectangle().fill(Theme.surfaceAlt).frame(height: 1)
                        .padding(.leading, 16 + lineInset).padding(.trailing, 16)
                }
            }
    }

    /// A piece of the coloured field that holds a whole day (today in the week): heading and card stand on it.
    /// The field is a little wider than the cards, so that these stay as wide as on all other days.
    @ViewBuilder
    func fieldPiece(_ isShown: Bool, isTop: Bool, isBottom: Bool) -> some View {
        if isShown {
            let top = isTop ? Theme.cornerRadius : 0, bottom = isBottom ? Theme.cornerRadius : 0
            background {
                UnevenRoundedRectangle(
                    topLeadingRadius: top, bottomLeadingRadius: bottom, bottomTrailingRadius: bottom,
                    topTrailingRadius: top, style: .continuous
                )
                .fill(Theme.butter)
                .padding(.horizontal, -Space.fieldEdge)
            }
        } else {
            self
        }
    }

    /// Every screen scrolls through the system's own list, so that scrolling, pulling to refresh and swiping an
    /// entry to the left behave like everywhere else on the phone. Only the look is ours.
    func screenList(spacing: CGFloat = 10) -> some View {
        listStyle(.plain)
            .scrollContentBackground(.hidden)
            .listRowSpacing(spacing)
            // The system makes low rows higher and puts them into the middle: the pieces of a card came apart, and the
            // name of a page stood below the bell.
            .environment(\.defaultMinListRowHeight, 1)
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
        Button(action: onDelete) { Label(tr("Löschen", "Delete"), systemImage: "trash") }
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
                    .font(.app(.small, .bold))
                    .tracking(1.2)
                Text("· \(count)")
                    .font(.app(.small, .semibold))
                Spacer()
                Image(systemName: folded ? "chevron.right" : "chevron.down")
                    .font(.app(.small, .bold))
            }
            .foregroundStyle(Theme.muted)
            .padding(.horizontal, 8)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityLabel("\(title), \(count), \(folded ? "ausklappen" : "einklappen")")
    }
}
