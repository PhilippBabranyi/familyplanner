import SwiftUI

/// The state of an entry that can be swiped to the left to reveal a button (Löschen).
struct SwipeReveal: Equatable {
    /// How far the entry moves to uncover the button.
    static let actionWidth: CGFloat = 92
    /// How far it has to be pulled before it stays open when let go.
    static let openThreshold: CGFloat = 46

    var isOpen = false

    /// Where the entry is while a finger has moved by `translation`. Never to the right of its place and never
    /// farther left than the button is wide.
    func offset(dragging translation: CGFloat) -> CGFloat {
        let start: CGFloat = isOpen ? -Self.actionWidth : 0
        return min(0, max(-Self.actionWidth, start + translation))
    }

    /// Lets go: stays open if the entry is pulled far enough, otherwise springs back.
    mutating func end(translation: CGFloat) {
        isOpen = offset(dragging: translation) <= -Self.openThreshold
    }

    /// Vertical scrolling is left alone: only a clearly sideways movement is a swipe.
    static func isSideways(_ translation: CGSize) -> Bool {
        abs(translation.width) > 10 && abs(translation.width) > 2 * abs(translation.height)
    }
}

/// Tells the week screen that a sideways swipe was meant for an entry, so that it does not also change the day.
final class SwipeClaim {
    private var claimed = false

    func claim() { claimed = true }

    /// True once if an entry claimed the swipe; the screen then ignores it.
    func consume() -> Bool {
        defer { claimed = false }
        return claimed
    }
}

private struct SwipeToDelete: ViewModifier {
    let claim: SwipeClaim
    let onDelete: () -> Void

    @State private var swipe = SwipeReveal()
    @State private var drag: CGFloat = 0

    func body(content: Content) -> some View {
        ZStack(alignment: .trailing) {
            Button(action: delete) {
                Text("Löschen")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: SwipeReveal.actionWidth - 10)
                    .frame(maxHeight: .infinity)
                    .background(Color.red, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
            }
            .buttonStyle(.plain)
            .opacity(swipe.isOpen || drag < 0 ? 1 : 0)
            .accessibilityIdentifier("swipe-delete")

            content
                .allowsHitTesting(!swipe.isOpen)
                .overlay {
                    // While the button is open, a tap on the entry closes it instead of opening the entry.
                    if swipe.isOpen {
                        Color.clear.contentShape(Rectangle()).onTapGesture { close() }
                    }
                }
                // The offset comes last: it moves the entry and this cover with it. An offset that came before
                // the cover would leave the cover in place, on top of the button, and the tap on Löschen would
                // only close the entry again.
                .offset(x: swipe.offset(dragging: drag))
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 12)
                .onChanged { value in
                    guard SwipeReveal.isSideways(value.translation) else { return }
                    claim.claim()
                    drag = value.translation.width
                }
                .onEnded { value in
                    if SwipeReveal.isSideways(value.translation) {
                        withAnimation(.snappy) {
                            swipe.end(translation: value.translation.width)
                            drag = 0
                        }
                    } else {
                        drag = 0
                    }
                    // The screen's own swipe ends in the same moment; after that the claim is not needed anymore.
                    DispatchQueue.main.async { _ = claim.consume() }
                }
        )
    }

    private func close() {
        withAnimation(.snappy) { swipe.isOpen = false }
    }

    private func delete() {
        close()
        onDelete()
    }
}

extension View {
    /// Swipe to the left uncovers a red Löschen button. `onDelete` asks to delete (the usual confirmation follows).
    @ViewBuilder
    func swipeToDelete(claim: SwipeClaim, onDelete: @escaping () -> Void, isEnabled: Bool = true) -> some View {
        if isEnabled {
            modifier(SwipeToDelete(claim: claim, onDelete: onDelete))
        } else {
            self
        }
    }
}
