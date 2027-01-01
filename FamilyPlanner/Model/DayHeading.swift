/// What stands above a day of the week.
enum DayHeading {
    /// "01.01." for "2027-01-01": day and month, always with two digits.
    static func date(_ iso: String) -> String {
        let parts = iso.split(separator: "-")
        guard parts.count == 3 else { return iso }
        return "\(parts[2]).\(parts[1])."
    }
}
