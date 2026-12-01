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

    var body: some View {
        Picker("Wie oft", selection: $settings.rhythm) {
            ForEach(Rhythm.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("rhythm-picker")
        switch settings.rhythm {
        case .daily:
            EmptyView()
        case .weekly:
            weekdayChips
        case .monthly:
            Stepper("Am \(settings.dayOfMonth). des Monats", value: $settings.dayOfMonth, in: 1...31)
                .accessibilityIdentifier("rhythm-day-of-month")
            if settings.dayOfMonth > 28 {
                Text("In kürzeren Monaten am letzten Tag des Monats.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
            }
        }
        Toggle("Endet am", isOn: $settings.hasEnd)
        if settings.hasEnd {
            DatePicker("Letzter Tag", selection: $settings.endDate, in: startsOn..., displayedComponents: .date)
        }
    }

    private var weekdayChips: some View {
        HStack(spacing: 6) {
            ForEach(Weekday.allCases) { day in
                let isOn = settings.weekdays.contains(day)
                Button {
                    if isOn { settings.weekdays.remove(day) } else { settings.weekdays.insert(day) }
                } label: {
                    Text(day.shortName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isOn ? Theme.surface : Theme.text)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(isOn ? Theme.accent : Theme.surfaceAlt, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(day.longName)
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .accessibilityIdentifier("rhythm-weekday-\(day.shortName)")
            }
        }
    }
}
