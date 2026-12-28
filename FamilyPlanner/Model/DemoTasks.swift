import Foundation

/// Tasks of every kind: late ones, ones that are due soon, and new ones that nobody has yet. A UI test asks for them
/// with `-seed-tasks`. Today in the demo is Tuesday, 24 November 2026.
enum DemoTasks {
    static let argument = "-seed-tasks"
    static var isOn: Bool { ProcessInfo.processInfo.arguments.contains(argument) }

    static let tasks = [
        TaskItem(
            id: "bike", title: "Fahrrad reparieren", assignee: "Alex", assigneeId: "Alex", dueOn: "2026-11-28",
            due: "bis 28.11.", status: .open
        ),
        TaskItem(
            id: "book", title: "Buch zurückgeben", assignee: "Alex", assigneeId: "Alex", dueOn: "2026-11-20",
            due: "bis 20.11.", status: .open, note: "Bücherei schließt um 18 Uhr"
        ),
        TaskItem(
            id: "course", title: "Anmeldung Ferienkurs", dueOn: "2026-12-01", due: "bis 1.12.", status: .open,
            cashCents: 4500
        ),
        TaskItem(id: "costume", title: "Kostüm für den Schultag", dueOn: "2026-11-27", due: "bis 27.11.", status: .open)
    ]
}
