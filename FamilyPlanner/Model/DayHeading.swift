/// What stands above a day of the week.
enum DayHeading {
    /// "01.01." for "2027-01-01": day and month, always with two digits.
    static func date(_ iso: String) -> String {
        let parts = iso.split(separator: "-")
        guard parts.count == 3 else { return iso }
        return "\(parts[2]).\(parts[1])."
    }
}

/// Where a day of the week stands, seen from today. It decides how the day looks.
enum DayTense: Equatable {
    case past, today, ahead

    /// Both days as `yyyy-MM-dd`, which sorts like the calendar.
    init(day: String, today: String) {
        self = day == today ? .today : (day < today ? .past : .ahead)
    }

    /// Past days step back.
    var isFaded: Bool { self == .past }
    /// Only today's weather is in colour.
    var hasColourfulWeather: Bool { self == .today }
}
