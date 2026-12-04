import SwiftUI

/// "„Titel“ gelöscht · Rückgängig" at the bottom of the screen. It goes away by itself after a few seconds.
struct UndoBar: View {
    let title: String
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text("„\(title)“ gelöscht")
                .font(.system(size: 15))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
            Spacer(minLength: 8)
            Button("Rückgängig", action: onUndo)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .accessibilityIdentifier("undo-button")
        }
        .padding(.horizontal, 18)
        .frame(height: 52)
        .background(Theme.surface, in: Capsule())
        .shadow(color: Theme.shadow, radius: 8, y: 2)
        .padding(.horizontal, 20)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("undo-bar")
    }
}

extension View {
    /// Shows the undo bar while `title` is set and hides it after `seconds`.
    func undoBar(
        _ title: String?,
        seconds: Double = 7,
        onUndo: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) -> some View {
        overlay(alignment: .bottom) {
            if let title {
                UndoBar(title: title, onUndo: onUndo)
                    .padding(.bottom, 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: title) {
                        try? await Task.sleep(for: .seconds(seconds))
                        if !Task.isCancelled { onDismiss() }
                    }
            }
        }
        .animation(.easeOut(duration: 0.2), value: title)
    }
}
