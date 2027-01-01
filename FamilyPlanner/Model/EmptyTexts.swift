import Foundation

/// What an empty screen says: why it is empty and what to do. Computed (not stored), so each reads the current
/// language at the moment it is shown.
enum EmptyTexts {
    static var emptyDay: String { tr("Nichts eingetragen", "Nothing scheduled") }
    static var emptyShopping: String {
        tr("Die Einkaufsliste ist leer. Schreib oben auf, was fehlt.",
           "The shopping list is empty. Note at the top what is missing.")
    }

    static var councilNothing: String { tr("Es wartet nichts. Danke euch!", "Nothing is waiting. Thank you!") }
    static var homeNothing: String { tr("Heute steht nichts an.", "Nothing on today.") }
    static var homeAllDone: String { tr("Für heute ist alles erledigt.", "Everything is done for today.") }

    static var noOpenTasks: String {
        tr("Keine offenen Aufgaben. Mit dem Plus legst du eine an.",
           "No open tasks. Add one with the plus.")
    }

    static func noTasks(in status: TaskStatus) -> String {
        switch status {
        case .open: return tr("Hier ist nichts mehr offen.", "Nothing open here.")
        case .doing: return tr("Gerade ist nichts in Arbeit.", "Nothing in progress right now.")
        case .done: return tr("Noch nichts erledigt.", "Nothing done yet.")
        }
    }
}
