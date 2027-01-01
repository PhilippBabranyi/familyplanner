/// Top-level destinations of the app.
enum Route: String, CaseIterable, Identifiable {
    case start
    case week
    case tasks
    case lists
    case diagnosis
    case notifications
    case occasions
    case council
    case more

    var id: String { rawValue }

    /// The tab that is highlighted while this destination is shown (Diagnose and Benachrichtigungen live under "Mehr").
    var tab: Route { [.diagnosis, .notifications, .occasions, .council].contains(self) ? .more : self }

    /// Destinations shown in the floating tab bar. The start screen (the dandelion) is always the first one.
    static let tabs: [Route] = [.start, .week, .tasks, .lists, .more]

    var title: String {
        switch self {
        case .start: return tr("Home", "Home")
        case .week: return tr("Woche", "Week")
        case .tasks: return tr("Aufgaben", "Tasks")
        case .lists: return tr("Listen", "Lists")
        case .diagnosis: return tr("Diagnose", "Diagnostics")
        case .notifications: return tr("Benachrichtigungen", "Notifications")
        case .occasions: return tr("Anlässe", "Occasions")
        case .council: return tr("Familienrat", "Family council")
        case .more: return tr("Mehr", "More")
        }
    }

    var systemImage: String {
        switch self {
        case .start: return "leaf"
        case .week: return "calendar"
        case .tasks: return "checkmark.square"
        case .lists: return "list.bullet"
        case .diagnosis: return "stethoscope"
        case .notifications: return "bell"
        case .occasions: return "gift"
        case .council: return "person.2"
        case .more: return "ellipsis"
        }
    }
}
