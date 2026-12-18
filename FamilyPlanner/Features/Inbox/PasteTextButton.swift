import SwiftUI

/// "Aus Zwischenablage": reads the copied text (a WhatsApp message, say) and asks for a suggestion.
struct PasteTextButton: View {
    @ObservedObject var inbox: InboxViewModel

    var body: some View {
        Button {
            Task { await inbox.suggest(fromText: UIPasteboard.general.string) }
        } label: {
            Label(
                inbox.isReadingText ? "Ich lese …" : "Aus Zwischenablage",
                systemImage: "doc.on.clipboard"
            )
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Theme.surface, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(inbox.isReadingText)
        .accessibilityIdentifier("paste-text")
    }
}

/// Why the last text or photo gave nothing, under the two buttons.
struct ReadMessage: View {
    @ObservedObject var inbox: InboxViewModel

    var body: some View {
        if let message = inbox.pasteMessage {
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("paste-message")
        }
    }
}
