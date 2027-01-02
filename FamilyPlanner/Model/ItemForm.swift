import Foundation

/// What the form of an appointment holds, without its look: title, when, for whom, and the things that are rarely
/// needed.
struct ItemForm {
    var title: String
    var note: String
    var place: String
    var date: Date
    var time: Date
    var isSeries: Bool {
        didSet {
            // "Every week" nearly always means the day that is already chosen.
            guard isSeries && weekdays.isEmpty else { return }
            weekdays = [WeekBuilder.weekday(of: date, calendar: WeekBuilder.calendar())]
        }
    }
    var weekdays: Set<Weekday>
    var hasEnd: Bool
    var endDate: Date
    var skipHolidays: Bool
    var assigneeId: String?
    var cash: String
    var alarmMinutes: Int?
    var remindMinutes: Int

    /// An existing appointment always wins; a suggestion from a mail fills the form of a new one.
    init(existing: StoredCalendarItem? = nil, prefill: CalendarItemDraft? = nil, defaultDate: Date) {
        let start = FormDates.date(fromISO: existing?.startsOn ?? prefill?.startsOn) ?? defaultDate
        let end = FormDates.date(fromISO: existing?.repeatUntil)
        title = existing?.title ?? prefill?.title ?? ""
        note = existing?.note ?? prefill?.note ?? ""
        place = existing?.place ?? ""
        date = start
        time = FormDates.date(from: existing?.time ?? prefill?.time ?? .at(9, 0))
        isSeries = existing?.isSeries ?? false
        weekdays = existing?.weekdays ?? []
        hasEnd = end != nil
        endDate = end ?? Calendar.current.date(byAdding: .month, value: 3, to: start) ?? start
        skipHolidays = existing?.skipHolidays ?? false
        assigneeId = existing?.assigneeId ?? prefill?.assigneeId
        cash = FormDates.text(fromCents: existing?.cashCents ?? prefill?.cashCents)
        alarmMinutes = existing?.alarmMinutes
        remindMinutes = existing?.remindMinutes ?? ReminderChoice.standard
    }

    var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty && (!isSeries || !weekdays.isEmpty)
    }

    /// An alarm rings on the phone of one person; children have none.
    var canRing: Bool { AlarmFields.ringsFor(assigneeId) }

    /// The days that are one tap away: today and tomorrow.
    static func quickDays(today: Date) -> [QuickDay] {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today
        return [
            QuickDay(title: tr("Heute", "Today"), date: today),
            QuickDay(title: tr("Morgen", "Tomorrow"), date: tomorrow)
        ]
    }

    func isOn(_ day: QuickDay) -> Bool { FormDates.iso(date) == FormDates.iso(day.date) }

    func draft(id: String?, source: MailSource?) -> CalendarItemDraft {
        CalendarItemDraft(
            id: id,
            title: title,
            note: note,
            startsOn: FormDates.iso(date),
            time: FormDates.time(from: time),
            weekdays: isSeries ? weekdays : [],
            repeatUntil: isSeries && hasEnd ? FormDates.iso(endDate) : nil,
            skipHolidays: isSeries && skipHolidays,
            assigneeId: assigneeId,
            cashCents: FormDates.cents(from: cash),
            alarmMinutes: canRing ? alarmMinutes : nil,
            source: id == nil ? source : nil,
            place: place,
            remindMinutes: remindMinutes
        )
    }
}

/// A day with a name, for one tap.
struct QuickDay: Identifiable {
    let title: String
    let date: Date

    var id: String { title }
}
