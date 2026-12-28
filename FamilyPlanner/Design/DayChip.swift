import SwiftUI

/// The small white button of a drop-off or pickup card ("Wer holt ab?", "Nur dieser Tag").
enum DayChip {
    /// Height of the capsule one sees.
    static let height: CGFloat = 34
    /// How much further than the capsule a finger can be off, above and below, to reach 44 points.
    static let extraReach: CGFloat = 5
}

extension View {
    /// Draws the capsule and lets the button react to a finger on 44 points, although it looks smaller.
    func dayChip() -> some View {
        font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 14)
            .frame(minHeight: DayChip.height)
            .background(Theme.surface, in: Capsule())
            .padding(.vertical, DayChip.extraReach)
            .contentShape(Rectangle())
    }
}
