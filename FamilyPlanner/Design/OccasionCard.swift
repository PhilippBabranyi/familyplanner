import SwiftUI

/// An occasion of the shown day as a card in the week: "🎂 Anna Test · Geburtstag, 46 Jahre".
struct OccasionCard: View {
    let occasion: Occasion
    let day: Date

    var body: some View {
        Text("\(occasion.titleWithSymbol) · \(occasion.label(on: day))")
            .font(.system(size: 15))
            .foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(Theme.surface, in: Capsule())
            .accessibilityIdentifier("occasion-card")
    }
}
