import Foundation

/// A readable copy of all the family's data as one JSON file, for keeping safe. It is made on the phone from what
/// the signed-in person can see, and it is not meant to be loaded back automatically (see docs/backup.md).
enum FamilyBackup {
    static let version = 2

    private struct File: Encodable {
        var app = "Familienplaner"
        var version = FamilyBackup.version
        var createdAt: String
        var members: [String]
        var calendar: [Entry]
        var holidays: [Holiday]
        var tasks: [TaskEntry]
        var lists: [ListEntry]
        var pickups: [Pickup]
        var dropoffs: [Pickup]
        var occasions: [OccasionEntry]
    }

    private struct OccasionEntry: Encodable {
        var name: String
        var kind: String
        var month: Int
        var day: Int
        var year: Int?
        var remindDays: Int
        var giftTask: Bool
    }

    private struct Entry: Encodable {
        var title: String
        var note: String?
        var place: String?
        var remindMinutes: Int
        var startsOn: String
        var time: String
        var weekdays: [String]
        var repeatUntil: String?
        var skipHolidays: Bool
        var assignee: String?
        var cashCents: Int?
        var alarmMinutes: Int?
    }

    private struct Holiday: Encodable {
        var name: String
        var startsOn: String
        var endsOn: String
    }

    private struct TaskEntry: Encodable {
        var title: String
        var assignee: String?
        var dueOn: String?
        var dueTime: String?
        var status: String
        var cashCents: Int?
        var alarmMinutes: Int?
        var note: String?
    }

    private struct ListEntry: Encodable {
        var name: String
        var kind: String
        var items: [ListItemEntry]
    }

    private struct ListItemEntry: Encodable {
        var name: String
        var quantity: String
        var note: String
        var section: String
        var done: Bool
    }

    private struct Pickup: Encodable {
        var child: String
        var weekday: String
        var time: String
    }

    /// Reads everything and returns the file. If anything cannot be read this throws, so that nobody keeps a
    /// backup that silently lacks a part.
    static func make(from source: FamilyDataSource, now: Date = Date()) async throws -> Data {
        async let calendars = source.loadCalendar()
        async let board = source.loadTasks()
        async let members = source.loadMembers()
        let loaded = try await calendars
        let taskBoard = try await board
        let memberList = try await members
        let listEntries = try await listEntries(from: source)
        let occasionList = await source.loadOccasions()
        let shared = loaded.first ?? CalendarData()
        let file = File(
            createdAt: ISO8601DateFormatter().string(from: now),
            members: memberList.map(\.name),
            calendar: shared.items.map(entry),
            holidays: shared.holidays.map { Holiday(name: $0.name, startsOn: $0.startsOn, endsOn: $0.endsOn) },
            tasks: taskBoard.tasks.map(taskEntry),
            lists: listEntries,
            pickups: loaded.flatMap(pickups),
            dropoffs: loaded.flatMap(dropoffs),
            occasions: occasionList.map(occasionEntry)
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(file)
    }

    /// All free-form lists (shopping, packing, ...) with their items. Any list that cannot be read makes the backup
    /// fail, as for the rest.
    private static func listEntries(from source: FamilyDataSource) async throws -> [ListEntry] {
        var entries: [ListEntry] = []
        for list in try await source.loadLists() {
            let items = try await source.loadListItems(listId: list.id)
            entries.append(ListEntry(
                name: list.name, kind: list.kind.databaseValue,
                items: items.map {
                    ListItemEntry(
                        name: $0.name, quantity: $0.quantity, note: $0.note, section: $0.section, done: $0.isDone
                    )
                }
            ))
        }
        return entries
    }

    static func fileName(now: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return "familienplaner-backup-\(formatter.string(from: now)).json"
    }

    private static func entry(_ item: StoredCalendarItem) -> Entry {
        Entry(
            title: item.title, note: item.note, place: item.place, remindMinutes: item.remindMinutes,
            startsOn: item.startsOn,
            time: item.time.description,
            weekdays: item.weekdays.sorted { $0.rawValue < $1.rawValue }.map(\.shortName),
            repeatUntil: item.repeatUntil, skipHolidays: item.skipHolidays, assignee: item.assignee,
            cashCents: item.cashCents, alarmMinutes: item.alarmMinutes
        )
    }

    private static func taskEntry(_ task: TaskItem) -> TaskEntry {
        TaskEntry(
            title: task.title, assignee: task.assignee, dueOn: task.dueOn, dueTime: task.dueTime,
            status: task.status.databaseValue, cashCents: task.cashCents, alarmMinutes: task.alarmMinutes,
            note: task.note.isEmpty ? nil : task.note
        )
    }

    private static func occasionEntry(_ occasion: Occasion) -> OccasionEntry {
        OccasionEntry(
            name: occasion.name, kind: occasion.kind.rawValue, month: occasion.month, day: occasion.day,
            year: occasion.year, remindDays: occasion.remindDays, giftTask: occasion.giftTask
        )
    }

    private static func dropoffs(_ data: CalendarData) -> [Pickup] {
        guard let child = data.child else { return [] }
        return data.dropoff.times.sorted { $0.key.rawValue < $1.key.rawValue }
            .map { Pickup(child: child.name, weekday: $0.key.shortName, time: $0.value.description) }
    }

    private static func pickups(_ data: CalendarData) -> [Pickup] {
        guard let child = data.child else { return [] }
        return data.pickups.sorted { $0.key.rawValue < $1.key.rawValue }
            .map { Pickup(child: child.name, weekday: $0.key.shortName, time: $0.value.description) }
    }
}
