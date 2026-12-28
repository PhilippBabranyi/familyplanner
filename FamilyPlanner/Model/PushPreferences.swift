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
        case .morning: return "Morgenliste"
        case .evening: return "Abendblick"
        case .entries: return "Neue Einträge"
        case .pickup: return "Abholung, Wegbringen und Losfahren"
        case .events: return "Terminerinnerung"
        case .tasks: return "Aufgabenerinnerung"
        case .occasions: return "Anlässe"
        case .recap: return "Monatsrückblick"
        }
    }

    var detail: String {
        switch self {
        case .morning: return "Was heute ansteht, morgens."
        case .evening: return "Was morgen ansteht, abends. Sonntags der Blick auf die ganze Woche."
        case .entries: return "Wenn jemand anderes etwas einträgt, das dich betrifft."
        case .pickup: return "Die Erinnerung vor Abholung und Wegbringen und der Hinweis beim Losgehen."
        case .events: return "Eine Stunde vor einem Termin, der dich betrifft (oder alle)."
        case .tasks: return "Am Abend vor der Fälligkeit, für Aufgaben, die dich betreffen (oder alle)."
        case .occasions: return "Geburtstage und andere Anlässe: am Tag selbst um 8:30 Uhr und vorher, wie eingestellt."
        case .recap: return "Am 1. des Monats: was im letzten Monat erledigt wurde."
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
