import Foundation

/// The kinds of push that each person can switch on or off for themselves. The raw values are the names the
/// database and the daily-digest function use.
enum PushKind: String, CaseIterable, Identifiable {
    case morning
    case evening
    case entries
    case pickup
    case events
    case tasks
    case occasions
    case recap

    var id: String { rawValue }

    var title: String {
        switch self {
        case .morning: return tr("Morgenliste", "Morning list")
        case .evening: return tr("Abendblick", "Evening look")
        case .entries: return tr("Neue Einträge", "New entries")
        case .pickup: return tr("Abholung, Wegbringen und Losfahren", "Pickup, drop-off and leaving")
        case .events: return tr("Terminerinnerung", "Appointment reminder")
        case .tasks: return tr("Aufgabenerinnerung", "Task reminder")
        case .occasions: return tr("Anlässe", "Occasions")
        case .recap: return tr("Monatsrückblick", "Monthly recap")
        }
    }

    var detail: String {
        switch self {
        case .morning: return tr("Was heute ansteht, morgens.", "What's on today, in the morning.")
        case .evening:
            return tr("Was morgen ansteht, abends. Sonntags der Blick auf die ganze Woche.",
                      "What's on tomorrow, in the evening. On Sundays a look at the whole week.")
        case .entries:
            return tr("Wenn jemand anderes etwas einträgt, das dich betrifft.",
                      "When someone else adds something that concerns you.")
        case .pickup:
            return tr("Die Erinnerung vor Abholung und Wegbringen und der Hinweis beim Losgehen.",
                      "The reminder before pickup and drop-off, and the nudge when it's time to leave.")
        case .events:
            return tr("Eine Stunde vor einem Termin, der dich betrifft (oder alle).",
                      "One hour before an appointment that concerns you (or everyone).")
        case .tasks:
            return tr("Am Abend vor der Fälligkeit, für Aufgaben, die dich betreffen (oder alle).",
                      "The evening before it's due, for tasks that concern you (or everyone).")
        case .occasions:
            return tr("Geburtstage und andere Anlässe: am Tag selbst um 8:30 Uhr und vorher, wie eingestellt.",
                      "Birthdays and other occasions: on the day at 8:30, and before, as set.")
        case .recap:
            return tr("Am 1. des Monats: was im letzten Monat erledigt wurde.",
                      "On the 1st of the month: what was done last month.")
        }
    }
}

/// What a person has switched off. Everything is on until they change it.
struct PushPreferences: Equatable {
    private(set) var off: Set<PushKind> = []

    func isOn(_ kind: PushKind) -> Bool { !off.contains(kind) }

    func setting(_ kind: PushKind, to enabled: Bool) -> PushPreferences {
        var copy = self
        if enabled { copy.off.remove(kind) } else { copy.off.insert(kind) }
        return copy
    }
}
