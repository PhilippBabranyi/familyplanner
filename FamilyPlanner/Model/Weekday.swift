/// Days of the week, Monday first (as used in Germany).
enum Weekday: Int, CaseIterable, Identifiable {
    case monday = 1
    case tuesday
    case wednesday
    case thursday
    case friday
    case saturday
    case sunday

    var id: Int { rawValue }

    var isWeekend: Bool { self == .saturday || self == .sunday }

    var shortName: String {
        switch self {
        case .monday: return tr("Mo", "Mon")
        case .tuesday: return tr("Di", "Tue")
        case .wednesday: return tr("Mi", "Wed")
        case .thursday: return tr("Do", "Thu")
        case .friday: return tr("Fr", "Fri")
        case .saturday: return tr("Sa", "Sat")
        case .sunday: return tr("So", "Sun")
        }
    }

    var longName: String {
        switch self {
        case .monday: return tr("Montag", "Monday")
        case .tuesday: return tr("Dienstag", "Tuesday")
        case .wednesday: return tr("Mittwoch", "Wednesday")
        case .thursday: return tr("Donnerstag", "Thursday")
        case .friday: return tr("Freitag", "Friday")
        case .saturday: return tr("Samstag", "Saturday")
        case .sunday: return tr("Sonntag", "Sunday")
        }
    }
}
