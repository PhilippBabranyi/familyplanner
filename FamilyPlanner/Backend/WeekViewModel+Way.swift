import Foundation

// One way to school or back on one day: who takes it, when, and whether it takes place.

@MainActor
extension WeekViewModel {
    /// The time of the way as in every week, nil if there is none on that weekday.
    func usualTime(of way: DayWay) -> TimeOfDay? {
        guard let date = WeekBuilder.date(fromISO: way.day, calendar: calendar) else { return nil }
        let data = calendarData(for: way.child?.id)
        let times = way.direction == .pickup ? data.pickups : data.dropoff.times
        return times[WeekBuilder.weekday(of: date, calendar: calendar)]
    }

    /// What is taken along on that weekday as a rule, nil for nothing.
    func usualNote(of way: DayWay) -> String? {
        guard way.direction == .pickup, let date = WeekBuilder.date(fromISO: way.day, calendar: calendar)
        else { return nil }
        let weekday = WeekBuilder.weekday(of: date, calendar: calendar)
        return PickupNotes.rhythm(
            on: way.day, weekday: weekday, notes: calendarData(for: way.child?.id).pickupNotes
        ).nilIfEmpty
    }

    /// What is entered for this day so far.
    func form(for way: DayWay) -> WayForm {
        let data = calendarData(for: way.child?.id)
        let isPickup = way.direction == .pickup
        let override = isPickup ? data.pickupOverrides[way.day] : data.dropoff.overrides[way.day]
        var form = WayForm(
            driver: isPickup ? data.pickupDrivers[way.day] : data.dropoff.drivers[way.day],
            time: usualTime(of: way) ?? (isPickup ? .at(15, 20) : DropoffData.standardTime)
        )
        if case let .time(time)? = override { form.time = time }
        form.isCancelled = override == .cancelled
        if isPickup, let note = data.pickupNoteOverrides[way.day] {
            form.extra = note
            form.bringsNothing = note.isEmpty
        }
        return form
    }

    /// Saves what was changed for this day, and only that.
    func save(_ form: WayForm, for way: DayWay) async -> Bool {
        let before = self.form(for: way)
        let usual = usualTime(of: way)
        let child = way.child?.id
        let override = form.override(usual: usual)
        let newDriver = form.driver != before.driver
        let newTime = override != before.override(usual: usual)
        return await change(tr(
            "\(way.title) konnte nicht gespeichert werden.",
            "\(way.title) could not be saved."
        )) { source in
            switch way.direction {
            case .pickup:
                if newDriver { try await source.setPickupDriver(day: way.day, memberId: form.driver, child: child) }
                if newTime { try await source.setPickupOverride(day: way.day, override: override, child: child) }
                if form.note != before.note {
                    try await source.setPickupNoteOverride(day: way.day, note: form.note, child: child)
                }
            case .dropoff:
                if newDriver { try await source.setDropoffDriver(day: way.day, memberId: form.driver, child: child) }
                if newTime { try await source.setDropoffOverride(day: way.day, override: override, child: child) }
            }
        }
    }

    /// Somebody takes over the way, chosen right where it is asked.
    func answer(_ way: DayWay, with member: Member) async -> Bool {
        var form = self.form(for: way)
        form.driver = member.id
        return await save(form, for: way)
    }

    /// The way does not take place on this day, or it does after all.
    func setCancelled(_ way: DayWay, cancelled: Bool) async -> Bool {
        var form = self.form(for: way)
        form.isCancelled = cancelled
        return await save(form, for: way)
    }
}
