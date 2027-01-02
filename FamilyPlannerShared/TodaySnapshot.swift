import Foundation

/// What the Apple Watch shows for today. The iPhone builds it and sends it over; the watch only displays it.
/// Plain text on purpose: the watch needs no knowledge of how the planner works.
struct TodaySnapshot: Codable, Equatable {
    struct Entry: Codable, Equatable, Identifiable {
        let id: String
        /// "HH:mm", nil for a task without a time of day.
        let time: String?
        let title: String
        /// Name of the person it is for, nil for everyone.
        let who: String?
        let isTask: Bool
        let isDone: Bool
        /// The id of the task, to finish it from the watch. Nil for appointments.
        var taskId: String? = nil
        /// Which colour of the family palette the person has. Nil for everyone.
        var colorIndex: Int? = nil
        /// True for an appointment that is marked as cancelled ("ausgefallen"). Nil: not cancelled.
        var cancelled: Bool? = nil
        /// The note of the appointment or task ("Buch mitnehmen"). Nil: none.
        var note: String? = nil
    }

    /// One open item of a list.
    struct ListLine: Codable, Equatable, Identifiable {
        let id: String
        let name: String
        /// "2 Pakete", empty if no amount was entered.
        var quantity: String = ""
        /// The heading it is under in the app ("Obst & Gemüse"). Nil: no heading. Older snapshots lack it.
        var section: String? = nil
    }

    /// One of the family's lists with what is still open in it.
    struct WatchList: Codable, Equatable, Identifiable {
        let id: String
        let name: String
        /// The name of the SF Symbol of the kind of list (cart, suitcase, ...).
        let icon: String
        var lines: [ListLine]
    }

    /// "Donnerstag, 3. Dezember".
    let dayTitle: String
    /// When the iPhone made this, so the watch can say how old it is.
    let madeAt: Date
    /// The name of the holiday, if today is one. There is no pickup then.
    let holiday: String?
    /// "Abholung Kim 15:20 · Sam", or "Abholung Kim 15:20 · noch niemand eingetragen". Nil: no pickup today.
    let pickup: String?
    let entries: [Entry]
    /// "Bargeld heute: 5,00 €", nil if nothing is needed.
    let cash: String?
    /// True if there is a pickup today and nobody is entered to do it.
    var pickupOpen: Bool? = nil
    /// Who is away today, e.g. "Skiurlaub · Sam, Alex" or "Abwesend · Familie". Nil: nobody. Older snapshots lack it.
    var away: String? = nil
    /// The lists with what is still open, in the order of the app. Nil on the days of the week and on snapshots made
    /// before the lists were sent. An empty array means that there is no list.
    var lists: [WatchList]? = nil
    /// The following days (tomorrow first), for the week on the watch. Nil on a snapshot of a following day itself,
    /// and on snapshots made before the week existed.
    var days: [TodaySnapshot]? = nil
    /// The language ("de"/"en") the phone showed when it built this, so the watch can match it. Nil on older
    /// snapshots, which the watch then shows in German.
    var language: String? = nil
}

/// The colours of the family palette, shared so that phone and watch show the same colour per person.
enum PersonColors {
    static let hexes: [UInt32] = [0x6C9BC4, 0x7DB48A, 0xA68CC7, 0xDCBF55, 0x5BB5B0, 0xC48FB0]
}

/// A request from the watch to the phone. The watch has no login, so the phone does the saving.
enum WatchCommand: Equatable {
    case completeTask(id: String)
    /// A tap on an item of a list on the watch: it is ticked off.
    case tickListItem(id: String)
    /// Something dictated on the watch: the phone lets the AI read it and puts the suggestion into the bell.
    case suggestFromText(String)

    var userInfo: [String: Any] {
        switch self {
        case let .completeTask(id): return ["command": "completeTask", "id": id]
        case let .tickListItem(id): return ["command": "tickListItem", "id": id]
        case let .suggestFromText(text): return ["command": "suggestText", "text": text]
        }
    }

    /// Anything that is not a known command gives nil.
    init?(userInfo: [String: Any]) {
        guard let name = userInfo["command"] as? String else { return nil }
        switch name {
        case "completeTask":
            guard let id = userInfo["id"] as? String, !id.isEmpty else { return nil }
            self = .completeTask(id: id)
        case "tickListItem":
            guard let id = userInfo["id"] as? String, !id.isEmpty else { return nil }
            self = .tickListItem(id: id)
        case "suggestText":
            let text = (userInfo["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !text.isEmpty else { return nil }
            self = .suggestFromText(text)
        default:
            return nil
        }
    }
}

extension TodaySnapshot {
    /// The same list with this task shown as done, so the watch answers a tap at once.
    func completing(taskId: String) -> TodaySnapshot {
        TodaySnapshot(
            dayTitle: dayTitle, madeAt: madeAt, holiday: holiday, pickup: pickup,
            entries: entries.map { entry in
                guard entry.taskId == taskId else { return entry }
                return Entry(
                    id: entry.id, time: entry.time, title: entry.title, who: entry.who, isTask: entry.isTask,
                    isDone: true, taskId: entry.taskId, colorIndex: entry.colorIndex,
                    cancelled: entry.cancelled, note: entry.note
                )
            },
            cash: cash, pickupOpen: pickupOpen, away: away, lists: lists, days: days, language: language
        )
    }
}

extension TodaySnapshot {
    /// The same lists with this item taken off, so the watch answers a tap at once.
    func ticked(listItemId: String) -> TodaySnapshot {
        var copy = self
        copy.lists = lists?.map { list in
            var changed = list
            changed.lines.removeAll { $0.id == listItemId }
            return changed
        }
        return copy
    }

    /// How many items are still open in all lists together.
    /// Shows the lines in blocks: a block has a heading (nil: none) and the lines under it, in the order of the lines.
    static func blocks(of lines: [ListLine]) -> [(heading: String?, lines: [ListLine])] {
        var blocks: [(heading: String?, lines: [ListLine])] = []
        for line in lines {
            if let last = blocks.last, last.heading == line.section {
                blocks[blocks.count - 1].lines.append(line)
            } else {
                blocks.append((line.section, [line]))
            }
        }
        return blocks
    }

    var openListItemCount: Int { lists?.reduce(0) { $0 + $1.lines.count } ?? 0 }
}

extension TodaySnapshot {
    /// "Fr 4." from "Freitag, 4. Dezember", for the list of days.
    var listTitle: String {
        let parts = dayTitle.components(separatedBy: ", ")
        guard parts.count == 2, let number = parts[1].split(separator: " ").first else { return dayTitle }
        return "\(parts[0].prefix(2)) \(number)"
    }

    /// One short line on what the day holds: "2 Einträge · Abholung", or "Nichts geplant".
    var overview: String {
        if let holiday { return tr("Ferien: \(holiday)", "Holiday: \(holiday)") }
        var parts: [String] = []
        if !entries.isEmpty {
            parts.append(entries.count == 1
                ? tr("1 Eintrag", "1 entry")
                : tr("\(entries.count) Einträge", "\(entries.count) entries"))
        }
        if pickup != nil { parts.append(tr("Abholung", "Pickup")) }
        if away != nil { parts.append(tr("Abwesend", "Away")) }
        return parts.isEmpty ? tr("Nichts geplant", "Nothing planned") : parts.joined(separator: " · ")
    }
}

extension TodaySnapshot {
    /// The key under which the phone puts the snapshot into the data it sends to the watch.
    static let contextKey = "today"

    /// After this long the watch says that the list may be out of date.
    static let staleAfter: TimeInterval = 6 * 60 * 60

    func isStale(at now: Date) -> Bool {
        now.timeIntervalSince(madeAt) > Self.staleAfter
    }

    /// Reads a snapshot from what the phone sent. Anything unreadable gives nil, never a crash.
    static func decode(context: [String: Any]) -> TodaySnapshot? {
        guard let data = context[contextKey] as? Data else { return nil }
        return try? JSONDecoder().decode(TodaySnapshot.self, from: data)
    }
}
