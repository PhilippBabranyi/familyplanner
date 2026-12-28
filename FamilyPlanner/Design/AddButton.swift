import SwiftUI

/// The look of the round plus button.
struct AddButtonLabel: View {
    var body: some View {
        Image(systemName: "plus")
            .font(.system(size: 24, weight: .bold))
            .foregroundStyle(Theme.surface)
            .frame(width: BottomBar.height, height: BottomBar.height)
            .background(Theme.accent, in: Circle())
            .contentShape(Circle())
            .shadow(color: Theme.shadow, radius: 8, x: 0, y: 4)
    }
}

/// Round plus button beside the menu.
struct AddButton: View {
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            AddButtonLabel()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Neu")
        .accessibilityIdentifier(identifier)
    }
}

extension View {
    /// The one place of the plus: at the lower right, beside the menu, on every page. There it covers no entry.
    func addButtonPlace<Plus: View>(@ViewBuilder _ plus: () -> Plus) -> some View {
        overlay(alignment: .bottomTrailing) {
            plus()
                .padding(.trailing, BottomBar.margin)
                .padding(.bottom, BottomBar.bottom)
        }
    }

    /// A plus that starts one thing right away.
    func addButton(identifier: String, action: @escaping () -> Void) -> some View {
        addButtonPlace { AddButton(identifier: identifier, action: action) }
    }
}
