import Foundation

/// What kind of occasion it is. It decides the symbol and the wording: a day of remembrance is quiet.
enum OccasionKind: String, CaseIterable, Identifiable {
    case birthday
    case deathday
    case anniversary
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .birthday: return tr("Geburtstag", "Birthday")
        case .deathday: return tr("Todestag", "Memorial day")
        case .anniversary: return tr("Jahrestag", "Anniversary")
        case .other: return tr("Sonstiges", "Other")
        }
    }

    var symbol: String {
        switch self {
        case .birthday: return "🎂"
        case .deathday: return "🕯️"
        case .anniversary: return "💐"
        case .other: return "📅"
        }
    }

    /// The same as a line symbol, for the week. A day of remembrance has a light, not a present.
    var systemImage: String {
        switch self {
        case .birthday: return "gift"
        case .deathday: return "flame"
        case .anniversary: return "heart"
        case .other: return "star"
        }
    }
}

/// Something that comes back every year: a birthday, a day of remembrance, an anniversary.
struct Occasion: Identifiable, Equatable {
    let id: String
    var name: String
    var kind: OccasionKind
    var month: Int
    var day: Int
    /// Year of birth (or of the wedding, ...); only used for "wird 40".
    var year: Int?
    /// How many days before the reminder comes; 0 = only on the day itself.
    var remindDays: Int
    /// True if a task "Geschenk: <name>" is made a week before (never for a day of remembrance).
    var giftTask = false

    /// The day in a year. The 29th of February is celebrated on the 28th in years without one.
    func date(in yearNumber: Int, calendar: Calendar = WeekBuilder.calendar()) -> Date? {
        let isLeap = calendar.range(of: .day, in: .month, for: calendar.date(from: DateComponents(
            year: yearNumber, month: 2, day: 1
        )) ?? Date())?.count == 29
        let dayNumber = (month == 2 && day == 29 && !isLeap) ? 28 : day
        return calendar.date(from: DateComponents(year: yearNumber, month: month, day: dayNumber))
    }

    /// The next time it happens, today included.
    func nextDate(from today: Date, calendar: Calendar = WeekBuilder.calendar()) -> Date? {
        let start = calendar.startOfDay(for: today)
        let thisYear = calendar.component(.year, from: start)
        if let candidate = date(in: thisYear, calendar: calendar), candidate >= start { return candidate }
        return date(in: thisYear + 1, calendar: calendar)
    }

    /// Whole days until the next time; 0 = today.
    func daysUntil(from today: Date, calendar: Calendar = WeekBuilder.calendar()) -> Int? {
        guard let next = nextDate(from: today, calendar: calendar) else { return nil }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: today), to: next).day
    }

    /// How old the person turns (or how many years it is) on the given date; nil without a year or before it.
    func years(on date: Date, calendar: Calendar = WeekBuilder.calendar()) -> Int? {
        guard let year else { return nil }
        let years = calendar.component(.year, from: date) - year
        return years > 0 ? years : nil
    }

    /// True if the occasion happens on this day (the 29th of February on the 28th in other years).
    func happens(on day: Date, calendar: Calendar = WeekBuilder.calendar()) -> Bool {
        let start = calendar.startOfDay(for: day)
        return date(in: calendar.component(.year, from: start), calendar: calendar) == start
    }

    /// What the day is, without "today" or "in 3 days": "Geburtstag, 46 Jahre", "Todestag", "Jahrestag, 10 Jahre".
    func label(on day: Date, calendar: Calendar = WeekBuilder.calendar()) -> String {
        let years = years(on: day, calendar: calendar)
        switch kind {
        case .birthday:
            return years.map { tr("Geburtstag, \($0) Jahre", "Birthday, turns \($0)") }
                ?? tr("Geburtstag", "Birthday")
        case .deathday: return tr("Todestag", "Memorial day")
        case .anniversary:
            return years.map { tr("Jahrestag, \($0) Jahre", "Anniversary, \($0) years") }
                ?? tr("Jahrestag", "Anniversary")
        case .other: return tr("Anlass", "Occasion")
        }
    }

    /// "Anna Test" with the symbol in front.
    var titleWithSymbol: String { "\(kind.symbol) \(name)" }

    /// What the line says: "Heute Geburtstag, 46 Jahre", "In 3 Tagen Todestag".
    func dayText(from today: Date, calendar: Calendar = WeekBuilder.calendar()) -> String {
        guard let days = daysUntil(from: today, calendar: calendar),
              let next = nextDate(from: today, calendar: calendar) else { return "" }
        let when: String
        switch days {
        case 0: when = tr("Heute", "Today")
        case 1: when = tr("Morgen", "Tomorrow")
        default: when = tr("In \(days) Tagen", "In \(days) days")
        }
        let years = years(on: next, calendar: calendar)
        switch kind {
        case .birthday:
            return years.map { tr("\(when) Geburtstag, \($0) Jahre", "\(when): birthday, turns \($0)") }
                ?? tr("\(when) Geburtstag", "\(when): birthday")
        case .deathday:
            return days == 0
                ? tr("Heute denken wir an dich", "Today we remember them")
                : tr("\(when) jährt sich der Todestag", "\(when): memorial day")
        case .anniversary:
            return years.map { tr("\(when) Jahrestag, \($0) Jahre", "\(when): anniversary, \($0) years") }
                ?? tr("\(when) Jahrestag", "\(when): anniversary")
        case .other: return when
        }
    }
}

/// What the occasion form delivers.
struct OccasionDraft: Equatable {
    /// The occasion that is changed; nil for a new one.
    var id: String?
    var name = ""
    var kind: OccasionKind = .birthday
    var month = 1
    var day = 1
    var year: Int?
    var remindDays = 7
    var giftTask = false

    init(id: String? = nil, name: String = "", kind: OccasionKind = .birthday, month: Int = 1, day: Int = 1,
         year: Int? = nil, remindDays: Int = 7, giftTask: Bool = false) {
        self.id = id
        self.name = name
        self.kind = kind
        self.month = month
        self.day = day
        self.year = year
        self.remindDays = remindDays
        self.giftTask = giftTask
    }

    init(_ occasion: Occasion) {
        self.init(
            id: occasion.id, name: occasion.name, kind: occasion.kind, month: occasion.month, day: occasion.day,
            year: occasion.year, remindDays: occasion.remindDays, giftTask: occasion.giftTask
        )
    }

    /// A day of remembrance gets no gift task, whatever the switch says.
    var wantsGiftTask: Bool { giftTask && kind != .deathday }

    /// The biggest day of the month (February has 29 so that a 29th can be kept).
    static func lastDay(ofMonth month: Int) -> Int {
        switch month {
        case 2: return 29
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    var cleanName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var isValid: Bool {
        !cleanName.isEmpty && cleanName.count <= 80 && (1...12).contains(month)
            && (1...Self.lastDay(ofMonth: month)).contains(day) && (0...60).contains(remindDays)
            && (year.map { (1800...2200).contains($0) } ?? true)
    }

    /// A day that does not exist in the chosen month (after changing the month) is moved to the last one.
    mutating func fitDay() { day = min(day, Self.lastDay(ofMonth: month)) }
}

/// How the list on "Anlässe" is ordered.
enum OccasionOrder: String, CaseIterable, Identifiable {
    case nextFirst
    case alphabetical

    var id: String { rawValue }

    var title: String { self == .nextFirst ? tr("Nächste zuerst", "Next first") : tr("A bis Z", "A to Z") }
}

/// Sorting and picking of the occasions for the lists.
enum OccasionPlan {
    /// The list as shown: only the names that contain the search text (any case, accents ignored, several words must
    /// all match), in the chosen order. A to Z: same name by the next day.
    static func visible(
        _ occasions: [Occasion], matching query: String, order: OccasionOrder, from today: Date
    ) -> [Occasion] {
        let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
        let found = occasions.filter { occasion in
            words.allSatisfy { occasion.name.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        }
        switch order {
        case .nextFirst:
            return sorted(found, from: today)
        case .alphabetical:
            return found.sorted { first, second in
                let byName = first.name.localizedCaseInsensitiveCompare(second.name)
                if byName != .orderedSame { return byName == .orderedAscending }
                return (first.daysUntil(from: today) ?? Int.max) < (second.daysUntil(from: today) ?? Int.max)
            }
        }
    }

    /// The next one first. Same day: by name.
    static func sorted(_ occasions: [Occasion], from today: Date) -> [Occasion] {
        occasions.sorted { first, second in
            let firstDays = first.daysUntil(from: today) ?? Int.max
            let secondDays = second.daysUntil(from: today) ?? Int.max
            if firstDays != secondDays { return firstDays < secondDays }
            return first.name.localizedCaseInsensitiveCompare(second.name) == .orderedAscending
        }
    }

    /// The ones that happen today.
    static func today(_ occasions: [Occasion], from today: Date) -> [Occasion] {
        sorted(occasions, from: today).filter { $0.daysUntil(from: today) == 0 }
    }

    /// The ones that happen on a day (for the week).
    static func on(_ day: Date, _ occasions: [Occasion]) -> [Occasion] {
        occasions.filter { $0.happens(on: day) }.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }
}
