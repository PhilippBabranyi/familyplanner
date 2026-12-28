import Foundation

/// The fullest day that Home has to cope with: an open pickup with something to take along, a drop-off, tasks and more
/// appointments than Home shows, and a birthday soon. A UI test asks for it with `-seed-full-day`.
enum DemoFullDay {
    static let argument = "-seed-full-day"
    static var isOn: Bool { ProcessInfo.processInfo.arguments.contains(argument) }

    /// Today in the demo.
    private static let today = "2026-11-24"

    static let tasks = [
        TaskItem(
            id: "form", title: "Formular abgeben", assignee: "Alex", assigneeId: "Alex", dueOn: today, dueTime: "09:00",
            due: "heute", status: .open
        ),
        TaskItem(
            id: "bike", title: "Fahrrad reparieren", assignee: "Sam", assigneeId: "Sam", dueOn: today, due: "heute",
            status: .open
        )
    ]

    static let birthday = Occasion(
        id: "occ-full", name: "Oma Berta Test", kind: .birthday, month: 11, day: 28, year: 1946, remindDays: 7
    )

    static func fill(_ calendar: CalendarData) -> CalendarData {
        var full = calendar
        full.items.append(StoredCalendarItem(
            id: "tue-parents", title: "Elternabend", note: nil, startsOn: today, time: .at(19, 0)
        ))
        full.pickupNoteOverrides[today] = "Buch zurückbringen"
        full.dropoff.times = [.tuesday: .at(8, 30)]
        full.dropoff.defaultDriver = "Sam"
        return full
    }
}

extension DemoData {
    /// What the demo starts with: the normal demo week, or the full day if a UI test asks for it.
    static var launchBoard: TaskBoard {
        DemoFullDay.isOn ? TaskBoard(tasks: taskBoard.tasks + DemoFullDay.tasks) : taskBoard
    }

    static var launchCalendar: CalendarData { DemoFullDay.isOn ? DemoFullDay.fill(calendarData) : calendarData }
}

extension DemoOccasions {
    static var launch: [Occasion] { DemoFullDay.isOn ? initial + [DemoFullDay.birthday] : initial }
}
