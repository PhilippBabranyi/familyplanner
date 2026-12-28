import SwiftUI

/// The field at the bottom of a list: type, press return, type the next one. It stands above the menu, and right above
/// the keyboard while one types.
struct QuickField: View {
    let prompt: String
    let identifier: String
    /// Adds the line. False if it could not be saved: then the text comes back.
    let add: (String) async -> Bool

    @State private var text = ""
    @State private var isKeyboardUp = false
    @FocusState private var isTyping: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "plus")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            TextField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(Theme.muted))
                .font(.system(size: 17))
                .foregroundStyle(Theme.text)
                .focused($isTyping)
                .submitLabel(.return)
                .onSubmit(submit)
                .accessibilityIdentifier(identifier)
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 52)
        .background {
            Capsule().fill(Color.white).shadow(color: Theme.shadow, radius: 8, x: 0, y: 4)
        }
        .contentShape(Capsule())
        .onTapGesture { isTyping = true }
        .padding(.horizontal, BottomBar.margin)
        .padding(.top, 8)
        .padding(.bottom, isKeyboardUp ? 8 : BottomBar.bottom + BottomBar.height + 10)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { note in
            // With a keyboard of its own the system only shows a low bar; then the menu stays in view.
            let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
            withAnimation(.easeOut(duration: 0.25)) { isKeyboardUp = (frame?.height ?? 0) > 150 }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.25)) { isKeyboardUp = false }
        }
    }

    /// Return adds the line and the cursor stays. On an empty line it closes the keyboard.
    private func submit() {
        let line = text.trimmingCharacters(in: .whitespacesAndNewlines)
        text = ""
        guard !line.isEmpty else { return }
        isTyping = true
        Task {
            if await !add(line), text.isEmpty { text = line }
        }
    }
}
