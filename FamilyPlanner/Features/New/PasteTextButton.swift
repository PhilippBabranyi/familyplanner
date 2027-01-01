import SwiftUI

/// "Kopierter Text": reads the copied text (a WhatsApp message, say) and asks for a suggestion.
struct PasteTextButton: View {
    @ObservedObject var inbox: InboxViewModel
    /// The text gave something.
    let done: () -> Void

    var body: some View {
        Button {
            Task {
                await inbox.suggest(fromText: UIPasteboard.general.string)
                if inbox.pasteMessage == nil { done() }
            }
        } label: {
            NewTile(title: tr("Kopierter Text", "Pasted text"), systemImage: "doc.on.clipboard",
                    isBusy: inbox.isReadingText)
        }
        .buttonStyle(.plain)
        .disabled(inbox.isReadingText)
        .accessibilityIdentifier("paste-text")
    }
}

/// Why what was shared from another app gave nothing.
struct ReadMessage: View {
    @ObservedObject var inbox: InboxViewModel

    var body: some View {
        if let message = inbox.pasteMessage {
            Text(message)
                .font(.app(.small))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("paste-message")
        }
    }
}
