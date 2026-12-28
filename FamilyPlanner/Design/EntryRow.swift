import SwiftUI

/// One line for something of the day, the same everywhere: an appointment has its time on the left, a task a circle
/// that ticks it off. A tap on the line opens it, the picture on the right says who it is for.
struct EntryRow: View {
    /// Room for the time or the circle.
    static let leading: CGFloat = 52
    static let height: CGFloat = 50

    let title: String
    var detail: String?
    var time: TimeOfDay?
    var person: String?
    /// Ends the identifiers "entry-…" and "tick-…".
    let identifier: String
    /// True as soon as the circle was tapped, until the entry is gone.
    var isTicked = false
    /// Ticks the entry off. Nil for an appointment: it has no circle.
    var tick: (() -> Void)?
    let open: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            if let tick { circle(tick) }
            Button(action: open) {
                HStack(spacing: 0) {
                    if tick == nil {
                        Text(time?.description ?? "")
                            .font(.system(size: 15, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Theme.muted)
                            .frame(width: Self.leading, alignment: .leading)
                    }
                    texts
                    AssigneeBadge(assignee: person)
                }
                .frame(minHeight: Self.height)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(spokenText)
            .accessibilityIdentifier("entry-\(identifier)")
        }
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.system(size: 17))
                .foregroundStyle(isTicked ? Theme.muted : Theme.text)
                .strikethrough(isTicked)
            if let detail {
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing, 8)
    }

    private func circle(_ tick: @escaping () -> Void) -> some View {
        Button(action: tick) {
            Image(systemName: isTicked ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 24))
                .foregroundStyle(isTicked ? Theme.accent : Theme.seed)
                .frame(width: Self.leading, height: Self.height, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isTicked)
        .accessibilityLabel("\(title) abhaken")
        .accessibilityIdentifier("tick-\(identifier)")
    }

    private var spokenText: String {
        [time.map { "\($0) Uhr" }, title, detail, person].compactMap { $0 }.joined(separator: ", ")
    }
}
