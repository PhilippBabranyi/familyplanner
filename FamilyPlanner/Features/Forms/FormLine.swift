import SwiftUI

/// The left side of a line for something that is rarely needed: a small sign and its name.
struct FormLineLabel: View {
    let title: String
    let systemImage: String
    /// Why it cannot be used just now.
    var hint: String?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 16))
                .foregroundStyle(Theme.muted)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).foregroundStyle(Theme.text)
                if let hint {
                    Text(hint)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                }
            }
        }
    }
}

/// One line for something that is rarely needed: its name on the left, what is set on the right, and one types right
/// there.
struct FormLine: View {
    let title: String
    let systemImage: String
    /// Said while nothing is set ("kein").
    let empty: String
    @Binding var text: String
    /// Longer texts go on in the next line.
    var wraps = false
    var unit: String?
    @FocusState private var isTyping: Bool

    var body: some View {
        // A field that can grow has no baseline of its first line; it would stand too low.
        HStack(alignment: wraps ? .top : .firstTextBaseline, spacing: 12) {
            FormLineLabel(title: title, systemImage: systemImage)
                .fixedSize()
                .accessibilityHidden(true)
            TextField(
                title, text: $text, prompt: Text(empty).foregroundStyle(Theme.muted),
                axis: wraps ? .vertical : .horizontal
            )
                .lineLimit(wraps ? 1...4 : 1...1)
                .multilineTextAlignment(.trailing)
                .foregroundStyle(Theme.text)
                .focused($isTyping)
            if let unit, !text.isEmpty { Text(unit).foregroundStyle(Theme.text) }
        }
        .contentShape(Rectangle())
        .onTapGesture { isTyping = true }
    }
}
