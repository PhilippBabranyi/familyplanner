import SwiftUI

/// The cash to have at hand this week: what is still missing on top, then what it is for, day by day. A tap on
/// the circle marks an entry as "besorgt".
struct WeekCashCard: View {
    let entries: [CashEntry]
    let onToggle: (CashEntry) -> Void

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
            }
            Text(missing == 0 ? "Alles besorgt" : "Noch zu besorgen: \(formattedEuros(cents: missing))")
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
                .accessibilityIdentifier("week-cash-missing")
            ForEach(entries) { entry in
                row(entry)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("week-cash-card")
    }

    private func row(_ entry: CashEntry) -> some View {
        HStack(spacing: 10) {
            Button { onToggle(entry) } label: {
                Image(systemName: entry.isReady ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(entry.isReady ? Theme.text : Theme.muted)
            }
            .buttonStyle(.plain)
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
