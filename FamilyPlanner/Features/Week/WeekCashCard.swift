import SwiftUI

/// The cash to have at hand this week: the sum on top (what to withdraw), then what it is for, day by day.
struct WeekCashCard: View {
    let entries: [CashEntry]

    private var total: Int { entries.reduce(0) { $0 + $1.cents } }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Bargeld diese Woche")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                Spacer()
                Text(formattedEuros(cents: total))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.text)
                    .accessibilityIdentifier("week-cash-total")
            }
            ForEach(entries) { entry in
                HStack {
                    Text("\(entry.day.shortName) · \(entry.title)")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    Spacer()
                    Text(formattedEuros(cents: entry.cents))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.muted)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("week-cash-card")
    }
}
