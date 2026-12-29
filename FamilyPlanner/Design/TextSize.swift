import SwiftUI

/// The sizes of all texts and signs. There are no others (the linter checks it), so that every page speaks with the
/// same voice. The font is the system's own, without serifs.
enum TextSize: CGFloat, CaseIterable {
    /// The name of a page.
    case title = 34
    /// Only for signs: the plus, the circle in front of a task.
    case sign = 24
    /// A day, a person, a question: what stands above a group of entries.
    case heading = 20
    /// What an entry is called.
    case body = 17
    /// Buttons and longer explanations.
    case detail = 15
    /// The second line of an entry.
    case small = 13
    /// The names in the menu.
    case tiny = 11
}

extension Font {
    static func app(_ size: TextSize, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size.rawValue, weight: weight)
    }
}
