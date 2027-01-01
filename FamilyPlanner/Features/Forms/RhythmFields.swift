import SwiftUI

/// What the person picks for a recurring task: the rhythm and, if wanted, the last day.
struct RhythmSettings: Equatable {
    var rhythm: Rhythm = .weekly
    var weekdays: Set<Weekday> = []
    var dayOfMonth = 1
    var hasEnd = false
    var endDate = Date()

    init() {}

    init(from series: TaskSeriesDraft) {
        rhythm = series.rhythm
        weekdays = series.weekdays
        dayOfMonth = series.dayOfMonth ?? 1
        let end = FormDates.date(fromISO: series.repeatUntil)
        hasEnd = end != nil
        endDate = end ?? Date()
    }

    /// Writes the rhythm into a series. Values the rhythm does not use are left empty.
    func fill(_ series: inout TaskSeriesDraft) {
        series.rhythm = rhythm
        series.weekdays = rhythm == .weekly ? weekdays : []
        series.dayOfMonth = rhythm == .monthly ? dayOfMonth : nil
        series.repeatUntil = hasEnd ? FormDates.iso(endDate) : nil
    }
}

/// Rhythm, weekdays or day of the month, and the optional end, for the forms of recurring tasks.
struct RhythmFields: View {
    @Binding var settings: RhythmSettings
    /// The first day; the end cannot be before it.
    let startsOn: Date

    /// Names the first line, for a form that wants to go to it.
    static let firstRow = "rhythm-row"

    var body: some View {
        Picker(tr("Wie oft", "How often"), selection: $settings.rhythm) {
            ForEach(Rhythm.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("rhythm-picker")
        .id(Self.firstRow)
        switch settings.rhythm {
        case .daily:
            EmptyView()
        case .weekly:
            WeekdayChips(selection: $settings.weekdays, identifier: "rhythm-weekday")
        case .monthly:
            Stepper(tr("Am \(settings.dayOfMonth). des Monats", "On day \(settings.dayOfMonth) of the month"),
                    value: $settings.dayOfMonth, in: 1...31)
                .accessibilityIdentifier("rhythm-day-of-month")
            if settings.dayOfMonth > 28 {
                Text(tr("In kürzeren Monaten am letzten Tag des Monats.",
                        "In shorter months on the last day of the month."))
                    .font(.app(.small))
                    .foregroundStyle(Theme.muted)
            }
        }
        Toggle(tr("Endet am", "Ends on"), isOn: $settings.hasEnd)
        if settings.hasEnd {
            DatePicker(tr("Letzter Tag", "Last day"), selection: $settings.endDate, in: startsOn...,
                       displayedComponents: .date)
        }
    }
}
