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
                Text("Bargeld diese Woche")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                Spacer()
                Text(formattedEuros(cents: total))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.text)
                    .accessibilityIdentifier("week-cash-total")
                Button { withAnimation { disclosure.toggle() } } label: {
                    Image(systemName: disclosure.isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // The card stays as slim as it was; only the reach of the arrow is bigger.
                .padding(-6)
                .accessibilityLabel(disclosure.isExpanded ? "Einzelpositionen ausblenden" : "Einzelpositionen anzeigen")
                .accessibilityIdentifier("week-cash-toggle")
            }
            if disclosure.isExpanded {
                Text(missing == 0 ? "Alles besorgt" : "Noch zu besorgen: \(formattedEuros(cents: missing))")
                    .font(.system(size: 13))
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
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("week-cash-card")
    }

    private func row(_ entry: CashEntry) -> some View {
        HStack(spacing: 10) {
            Button { onToggle(entry) } label: {
                Image(systemName: entry.isReady ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(entry.isReady ? Theme.text : Theme.muted)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.leading, -12)
            .disabled(entry.sourceId == nil)
            .accessibilityLabel(entry.isReady ? "Als nicht besorgt markieren" : "Als besorgt markieren")
            .accessibilityIdentifier("cash-ready-\(entry.id)")
            Text("\(entry.day.shortName) · \(entry.title)")
                .font(.system(size: 14))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
            Spacer()
            Text(formattedEuros(cents: entry.cents))
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.muted)
        }
        .opacity(entry.isReady ? 0.55 : 1)
    }
}
