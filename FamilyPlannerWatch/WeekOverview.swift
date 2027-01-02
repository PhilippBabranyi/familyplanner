import SwiftUI

/// The week: one row per day, a tap shows the day. Today is the first row and has a light green background.
struct WeekOverview: View {
    let days: [TodaySnapshot]
    let open: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            DayHeader(small: range, big: tr("Woche", "Week"))
            ForEach(days.indices, id: \.self) { index in
                Button { open(index) } label: { row(days[index], today: index == 0) }
                    .buttonStyle(.plain)
            }
        }
    }

    private var range: String {
        guard let first = days.first, let last = days.last else { return "" }
        return "\(first.listTitle) – \(last.listTitle)"
    }

    private func row(_ day: TodaySnapshot, today: Bool) -> some View {
        let alert = day.pickupOpen == true
        return HStack(spacing: 8) {
            Text(day.listTitle)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(WatchTheme.text)
            Spacer(minLength: 0)
            Text(day.overview)
                .font(.system(size: 12, weight: alert ? .bold : .regular))
                .foregroundStyle(alert ? WatchTheme.pickupText : WatchTheme.muted)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(today ? WatchTheme.sageLight : WatchTheme.card,
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(WatchTheme.cardEdge))
    }
}
