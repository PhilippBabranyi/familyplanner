import SwiftUI

/// Whether the single positions of the cash card are shown. Closed at first: only the sum is visible.
struct CashDisclosure: Equatable {
    private(set) var isExpanded = false

    mutating func toggle() {
        isExpanded.toggle()
    }

    /// The entries to list: none while closed.
    func visible(_ entries: [CashEntry]) -> [CashEntry] {
        isExpanded ? entries : []
    }
}

/// The cash to have at hand this week. Shows the sum; a small arrow on the right opens the positions, day by day,
/// with what is still missing on top. A tap on the circle marks an entry as "besorgt".
struct WeekCashCard: View {
    let entries: [CashEntry]
    let onToggle: (CashEntry) -> Void
    @State private var disclosure = CashDisclosure()

    private var total: Int { entries.reduce(0) { $0 + $1.cents } }
    private var missing: Int { entries.filter { !$0.isReady }.reduce(0) { $0 + $1.cents } }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(tr("Bargeld diese Woche", "Cash this week"))
                    .font(.app(.small, .semibold))
                    .foregroundStyle(Theme.muted)
                Spacer()
                Text(formattedEuros(cents: total))
                    .font(.app(.heading, .bold))
                    .foregroundStyle(Theme.text)
                    .accessibilityIdentifier("week-cash-total")
                Button { withAnimation { disclosure.toggle() } } label: {
                    Image(systemName: disclosure.isExpanded ? "chevron.up" : "chevron.down")
                        .font(.app(.detail, .semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // The card stays as slim as it was; only the reach of the arrow is bigger.
                .padding(-6)
                .accessibilityLabel(disclosure.isExpanded
                    ? tr("Einzelpositionen ausblenden", "Hide items") : tr("Einzelpositionen anzeigen", "Show items"))
                .accessibilityIdentifier("week-cash-toggle")
            }
            if disclosure.isExpanded {
                Text(missing == 0
                    ? tr("Alles besorgt", "All ready")
                    : "\(tr("Noch zu besorgen", "Still to get")): \(formattedEuros(cents: missing))")
                    .font(.app(.small))
                    .foregroundStyle(Theme.muted)
                    .accessibilityIdentifier("week-cash-missing")
            }
            ForEach(disclosure.visible(entries)) { entry in
                row(entry)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(Theme.surface, in: Theme.card)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("week-cash-card")
    }

    private func row(_ entry: CashEntry) -> some View {
        HStack(spacing: 10) {
            Button { onToggle(entry) } label: {
                Image(systemName: entry.isReady ? "checkmark.circle.fill" : "circle")
                    .font(.app(.sign))
                    .foregroundStyle(entry.isReady ? Theme.text : Theme.muted)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.leading, -12)
            .disabled(entry.sourceId == nil)
            .accessibilityLabel(entry.isReady
                ? tr("Als nicht besorgt markieren", "Mark as not ready") : tr("Als besorgt markieren", "Mark as ready"))
            .accessibilityIdentifier("cash-ready-\(entry.id)")
            Text("\(entry.day.shortName) · \(entry.title)")
                .font(.app(.detail))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
            Spacer()
            Text(formattedEuros(cents: entry.cents))
                .font(.app(.detail, .medium))
                .foregroundStyle(Theme.muted)
        }
        .opacity(entry.isReady ? 0.55 : 1)
    }
}
