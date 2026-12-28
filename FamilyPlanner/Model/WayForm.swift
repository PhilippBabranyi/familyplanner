import Foundation

/// What can be decided for one way to school or back on one day.
struct WayForm: Equatable {
    /// Who takes it (member id). Nil: nobody for a pickup, as usual for a drop-off.
    var driver: String?
    var time: TimeOfDay
    var isCancelled = false
    /// What to take along on this day in addition to the usual.
    var extra = ""
    /// Nothing is taken along on this day, not even the usual.
    var bringsNothing = false

    /// The change of the time that is stored; nil if the day is as usual.
    func override(usual: TimeOfDay?) -> PickupOverride? {
        if isCancelled { return .cancelled }
        return time == usual ? nil : .time(time)
    }

    /// The note of the day that is stored: nil is as usual, an empty text means nothing at all.
    var note: String? {
        if bringsNothing { return "" }
        let text = extra.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}
