/// Top-level destinations of the app.
enum Route: String, CaseIterable, Identifiable {
    case start
    case week
    case tasks
    case shopping
    case lists
    case diagnosis
    case notifications
    case more

    var id: String { rawValue }

    /// The tab that is highlighted while this destination is shown (Diagnose and Benachrichtigungen live under "Mehr").
    var tab: Route { self == .diagnosis || self == .notifications ? .more : self }

    /// Destinations shown in the floating tab bar. The start screen (the dandelion) is always the first one.
    static let tabs: [Route] = [.start, .week, .tasks, .shopping, .lists, .more]

    var title: String {
        switch self {
        case .start: return "Start"
        case .week: return "Woche"
        case .tasks: return "Aufgaben"
        case .shopping: return "Einkauf"
        case .lists: return "Listen"
        case .diagnosis: return "Diagnose"
        case .notifications: return "Benachrichtigungen"
        case .more: return "Mehr"
        }
    }

    var systemImage: String {
        switch self {
        case .start: return "leaf"
        case .week: return "calendar"
        case .tasks: return "checkmark.square"
        case .shopping: return "cart"
        case .lists: return "list.bullet"
        case .diagnosis: return "stethoscope"
        case .notifications: return "bell"
        case .more: return "ellipsis"
        }
    }
}
