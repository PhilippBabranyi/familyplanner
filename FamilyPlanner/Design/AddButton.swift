import SwiftUI

/// The round plus beside the menu. It is drawn once for the whole app (`BottomControls`), so it is at the same place on
/// every page and always offers the same (`NewSheet`).
struct AddButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Theme.surface)
                .frame(width: BottomBar.height, height: BottomBar.height)
                .background(Theme.accent, in: Circle())
                .contentShape(Circle())
                .shadow(color: Theme.shadow, radius: 8, x: 0, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Neu")
        .accessibilityIdentifier("add-new")
    }
}

/// The menu and the plus. The keyboard covers them instead of pushing them up: there the room is needed for typing.
struct BottomControls: View {
    let selection: Route
    let select: (Route) -> Void
    let add: () -> Void

    var body: some View {
        HStack(spacing: BottomBar.gap) {
            FloatingTabBar(selection: selection, select: select)
            AddButton(action: add)
        }
        .padding(.horizontal, BottomBar.margin)
        .padding(.bottom, BottomBar.bottom)
        .frame(maxHeight: .infinity, alignment: .bottom)
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }
}
