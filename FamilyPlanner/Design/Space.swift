import SwiftUI

/// The distances that make a page calm. They are named here once, so that all pages breathe in the same way.
enum Space {
    /// The name of a page and the bell stand this much below the edge the system gives.
    static let top: CGFloat = 6
    /// Below the name of a page, in addition to the usual distance between two things.
    static let belowTitle: CGFloat = 8
    /// Above the heading of a group (a day, a person).
    static let aboveHeading: CGFloat = 18
    /// Above a day of the week: a little more, the week is the fullest page.
    static let aboveDay: CGFloat = 28
    /// Between the heading of a group and its card.
    static let belowHeading: CGFloat = 8
    /// How far the field behind a whole day reaches around its cards.
    static let fieldEdge: CGFloat = 8
    /// Above the date inside that field.
    static let inField: CGFloat = 12
}

extension View {
    /// The place of a heading of a group: closer to its own card than to the group before it.
    func groupHeading(above: CGFloat = Space.aboveHeading) -> some View {
        padding(.horizontal, 4)
            .padding(.top, above)
            .padding(.bottom, Space.belowHeading)
    }
}
