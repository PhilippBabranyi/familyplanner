import SwiftUI

/// "Ferien: Winterferien · kein Pickup", shown on a day inside the holidays.
struct HolidayChip: View {
    let name: String

    var body: some View {
        Text("Ferien: \(name) · kein Pickup")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(Theme.sage, in: Capsule())
    }
}

/// What a day without any entry says.
struct EmptyDayText: View {
    var body: some View {
        Text(EmptyTexts.emptyDay)
            .font(.system(size: 15))
            .foregroundStyle(Theme.muted)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 90)
            .accessibilityIdentifier("week-empty-day")
    }
}
