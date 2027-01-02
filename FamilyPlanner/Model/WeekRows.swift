import Foundation

/// One row of the week, which is a single list from Monday to Sunday.
struct WeekRow: Identifiable, Equatable {
    enum Content: Equatable {
        /// The cash to have at hand this week.
        case cash
        case heading
        case holiday(String)
        case absence(Absence)
        case occasion(Occasion)
        case entry(DayEntry)
        /// The day has nothing.
        case empty
    }

    let id: String
    let day: Weekday
    let content: Content
    /// The rows of a day look like one card: the first has the round corners at the top, the last at the bottom.
    var isFirst = false
    var isLast = false
}

/// What the strip at the top says about a day.
struct DayMark: Identifiable, Equatable {
    let day: Weekday
    /// Day of the month.
    let number: Int
    /// How many entries take place.
    let count: Int
    /// "Wer holt ab?" while nobody is entered for a way that is still ahead.
    var question: String?
    var isToday = false

    var id: Int { day.rawValue }

    /// For VoiceOver: "Dienstag, 24., 4 Einträge, Wer holt ab?"
    var spokenText: String {
        let entries = count == 0
            ? EmptyTexts.emptyDay
            : (count == 1 ? tr("1 Eintrag", "1 entry") : tr("\(count) Einträge", "\(count) entries"))
        return ["\(day.longName), \(number).", entries, question].compactMap { $0 }.joined(separator: ", ")
    }
}

/// Everything the week page shows, day by day.
struct WeekContent {
    var entries: [Weekday: [DayEntry]] = [:]
    /// Holidays and absences come from here.
    var plan: WeekPlan
    var occasions: [Weekday: [Occasion]] = [:]
    /// The day the page begins with: today, or Monday in another week. The cash of the week stands right above it, so
    /// that it is seen without scrolling.
    var startDay = Weekday.monday

    static let cashId = "cash"

    var rows: [WeekRow] { Weekday.allCases.flatMap { rowsOfDay($0) } }

    /// The row to scroll to for a day.
    func target(_ day: Weekday) -> String { hasCash(on: day) ? Self.cashId : Self.headingId(day) }

    static func headingId(_ day: Weekday) -> String { "day-\(day.rawValue)" }

    private func hasCash(on day: Weekday) -> Bool { day == startDay && !plan.cashEntries.isEmpty }

    private func rowsOfDay(_ day: Weekday) -> [WeekRow] {
        var rows: [WeekRow] = []
        if hasCash(on: day) { rows.append(WeekRow(id: Self.cashId, day: day, content: .cash)) }
        rows.append(WeekRow(id: Self.headingId(day), day: day, content: .heading))
        var card: [WeekRow] = []
        if let holiday = plan.holidays[day] {
            card.append(WeekRow(id: "holiday-\(day.rawValue)", day: day, content: .holiday(holiday)))
        }
        card += (plan.absences[day] ?? []).map {
            WeekRow(id: "absence-\($0.id)-\(day.rawValue)", day: day, content: .absence($0))
        }
        card += (occasions[day] ?? []).map {
            WeekRow(id: "occasion-\($0.id)-\(day.rawValue)", day: day, content: .occasion($0))
        }
        card += (entries[day] ?? []).map { WeekRow(id: $0.id, day: day, content: .entry($0)) }
        guard !card.isEmpty else { return rows + [WeekRow(id: "empty-\(day.rawValue)", day: day, content: .empty)] }
        card[0].isFirst = true
        card[card.count - 1].isLast = true
        return rows + card
    }

    /// The seven days of the strip. `number` gives the day of the month.
    func marks(today: Weekday?, number: (Weekday) -> Int) -> [DayMark] {
        Weekday.allCases.map { day in
            let all = entries[day] ?? []
            let open = all.compactMap { entry -> String? in
                guard entry.isOpen, case let .way(way) = entry.kind else { return nil }
                return way.question
            }
            return DayMark(
                day: day, number: number(day), count: all.filter { !$0.isCancelled }.count, question: open.first,
                isToday: day == today
            )
        }
    }
}

/// Which day the list shows at its top, so that the strip can mark it while the finger scrolls.
struct WeekPlace {
    /// A heading this close to the top counts as being there.
    static let reach: Double = 60
    /// Distance of the headings on the screen from the top of the list.
    private var tops: [Weekday: Double] = [:]

    mutating func heading(of day: Weekday, isAt top: Double) { tops[day] = top }

    mutating func headingLeft(_ day: Weekday) { tops[day] = nil }

    /// True while the end of the list is on the screen. Then the last headings can never reach the top.
    private var isAtEnd = false

    mutating func listEnd(isVisible: Bool) { isAtEnd = isVisible }

    /// The marked day when the list may be at its end: there the day that is marked stays as long as its heading is on
    /// the screen, otherwise it is the last day in sight. Anywhere else the top of the list decides.
    func day(keeping current: Weekday?) -> Weekday? {
        guard isAtEnd else { return day }
        if let current, tops[current] != nil { return current }
        return tops.keys.max(by: { $0.rawValue < $1.rawValue }) ?? day
    }

    /// The last day whose heading has reached the top. If only later headings are on the screen, it is the day before
    /// the first of them. Nil if no heading is seen: then the day stays as it was.
    var day: Weekday? {
        if let above = tops.filter({ $0.value <= Self.reach }).keys.max(by: { $0.rawValue < $1.rawValue }) {
            return above
        }
        guard let next = tops.keys.min(by: { $0.rawValue < $1.rawValue }) else { return nil }
        return Weekday(rawValue: next.rawValue - 1) ?? next
    }
}

/// "23.–29. November", with both months if the week spans two, and with the year if it is not the one of today.
enum WeekRange {
    static func text(from start: Date, today: Date, calendar: Calendar = WeekBuilder.calendar()) -> String {
        guard let end = calendar.date(byAdding: .day, value: 6, to: start) else { return "" }
        let isGerman = LanguageManager.shared.language == .de
        let formatter = DateFormatter()
        formatter.locale = LanguageManager.shared.language.locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        let sameMonth = calendar.isDate(start, equalTo: end, toGranularity: .month)
        let isThisYear = calendar.component(.year, from: start) == calendar.component(.year, from: today)
        if isGerman {
            // "23.–29. November", with both months if the week spans two, and the year if it is not this one.
            formatter.dateFormat = sameMonth ? "d." : "d. MMMM"
            let first = formatter.string(from: start)
            formatter.dateFormat = isThisYear ? "d. MMMM" : "d. MMMM yyyy"
            return "\(first)–\(formatter.string(from: end))"
        }
        // English: "November 23–29", "November 30 – December 6", with the year when it is not this one.
        formatter.dateFormat = "MMMM d"
        let first = formatter.string(from: start)
        formatter.dateFormat = isThisYear ? (sameMonth ? "d" : "MMMM d") : (sameMonth ? "d, yyyy" : "MMMM d, yyyy")
        let last = formatter.string(from: end)
        return sameMonth ? "\(first)–\(last)" : "\(first) – \(last)"
    }
}
