import Foundation
import Supabase

/// A row of `task_series` as the database sends it.
struct TaskSeriesRow: Decodable {
    let id: UUID
    let title: String
    let assignee: UUID?
    let assigneePerson: UUID?
    let dueTime: String?
    let cashCents: Int?
    let rhythm: String
    let weekdays: [Int]
    let dayOfMonth: Int?
    let startsOn: String
    let repeatUntil: String?

    enum CodingKeys: String, CodingKey {
        case id, title, assignee, rhythm, weekdays
        case assigneePerson = "assignee_person"
        case dueTime = "due_time"
        case cashCents = "cash_cents"
        case dayOfMonth = "day_of_month"
        case startsOn = "starts_on"
        case repeatUntil = "repeat_until"
    }

    func makeDraft() -> TaskSeriesDraft {
        TaskSeriesDraft(
            id: id.uuidString,
            title: title,
            assigneeId: PeopleNames.memberId(member: assignee, person: assigneePerson),
            dueTime: dueTime.flatMap { TimeOfDay(databaseValue: $0) }.map { $0.description },
            cashCents: cashCents,
            rhythm: Rhythm(rawValue: rhythm) ?? .weekly,
            weekdays: Set(weekdays.compactMap { Weekday(rawValue: $0) }),
            dayOfMonth: dayOfMonth,
            startsOn: startsOn,
            repeatUntil: repeatUntil
        )
    }
}

/// What the app sends. Values the rhythm does not use are sent as empty, so that switching the rhythm cleans up.
struct TaskSeriesWrite: Encodable {
    let familyId: UUID?
    let draft: TaskSeriesDraft

    enum CodingKeys: String, CodingKey {
        case familyId = "family_id"
        case title, assignee, rhythm, weekdays
        case assigneePerson = "assignee_person"
        case dueTime = "due_time"
        case cashCents = "cash_cents"
        case dayOfMonth = "day_of_month"
        case startsOn = "starts_on"
        case repeatUntil = "repeat_until"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        // family_id is only sent when inserting; it never changes afterwards.
        if let familyId { try container.encode(familyId, forKey: .familyId) }
        let columns = AssigneeColumns(memberId: draft.assigneeId)
        try container.encode(draft.title, forKey: .title)
        try container.encode(columns.member, forKey: .assignee)
        try container.encode(columns.person, forKey: .assigneePerson)
        try container.encode(draft.dueTime, forKey: .dueTime)
        try container.encode(draft.cashCents, forKey: .cashCents)
        try container.encode(draft.rhythm.rawValue, forKey: .rhythm)
        let days = draft.rhythm == .weekly ? draft.weekdays.map(\.rawValue).sorted() : []
        try container.encode(days, forKey: .weekdays)
        try container.encode(draft.rhythm == .monthly ? draft.dayOfMonth : nil, forKey: .dayOfMonth)
        try container.encode(draft.startsOn, forKey: .startsOn)
        try container.encode(draft.repeatUntil, forKey: .repeatUntil)
    }
}

extension SupabaseDataSource {
    func loadTaskSeries(id: String) async throws -> TaskSeriesDraft? {
        let rows: [TaskSeriesRow] = try await client.from("task_series")
            .select("id,title,assignee,assignee_person,due_time,cash_cents,rhythm,weekdays,day_of_month,"
                + "starts_on,repeat_until")
            .eq("id", value: id)
            .limit(1)
            .execute().value
        return rows.first?.makeDraft()
    }

    func saveTaskSeries(_ draft: TaskSeriesDraft) async throws {
        if let id = draft.id {
            try await client.from("task_series")
                .update(TaskSeriesWrite(familyId: nil, draft: draft))
                .eq("id", value: id).execute()
        } else {
            try await client.from("task_series")
                .insert(TaskSeriesWrite(familyId: try await familyId(), draft: draft)).execute()
        }
    }

    func deleteTaskSeries(id: String) async throws {
        try await client.from("task_series").delete().eq("id", value: id).execute()
    }
}
