import Foundation

/// What an empty screen says: why it is empty and what to do.
enum EmptyTexts {
    static let emptyDay = "Für diesen Tag ist nichts eingetragen. Mit + legst du etwas an."
    static let emptyShopping = "Die Einkaufsliste ist leer. Schreib oben auf, was fehlt."

    static let homeNothing = "Heute steht nichts an."
    static let homeAllDone = "Für heute ist alles erledigt."

    static let noNewTasks = "Nichts Neues, alles ist verteilt."
    static let noRunningTasks = "Gerade läuft nichts. Wähle bei einer neuen Aufgabe, wer sie macht."

    static func noTasks(in status: TaskStatus) -> String {
        switch status {
        case .open: return "Hier ist nichts mehr offen."
        case .doing: return "Gerade ist nichts in Arbeit."
        case .done: return "Noch nichts erledigt."
        }
    }
}
