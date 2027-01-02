import Foundation

// The drop-off ("Wegbringen") of the children. Like the pickup, every function that is about one child takes the
// child's id; nil means the first child.

@MainActor
extension WeekViewModel {
    /// The standing driver of a child (member id), nil for nobody.
    func dropoffDefaultDriver(child: String? = nil) -> String? {
        calendarData(for: child).dropoff.defaultDriver
    }

    func saveDropoffTimes(_ times: [Weekday: TimeOfDay], remindMinutes: Int, child: String? = nil) async -> Bool {
        await change(tr(
            "Die Zeiten zum Wegbringen konnten nicht gespeichert werden.",
            "The drop-off times could not be saved."
        )) {
            try await $0.setDropoffTimes(times, remindMinutes: remindMinutes, child: child)
        }
    }

    func setDropoffDefaultDriver(memberId: String?, child: String? = nil) async -> Bool {
        await change(tr(
            "Wer standardmäßig wegbringt, konnte nicht gespeichert werden.",
            "The usual drop-off person could not be saved."
        )) {
            try await $0.setDropoffDefaultDriver(memberId: memberId, child: child)
        }
    }
}
