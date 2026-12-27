import Foundation
import Supabase

struct OccasionRow: Decodable {
    let id: UUID
    let name: String
    let kind: String
    let month: Int
    let day: Int
    let birthYear: Int?
    let remindDays: Int
    /// Missing before the migration of step 2: then there is no gift task.
    var giftTask: Bool?

    enum CodingKeys: String, CodingKey {
        case id, name, kind, month, day
        case birthYear = "birth_year"
        case remindDays = "remind_days"
        case giftTask = "gift_task"
    }

    func makeOccasion() -> Occasion {
        Occasion(
            id: id.uuidString, name: name, kind: OccasionKind(rawValue: kind) ?? .other, month: month, day: day,
            year: birthYear, remindDays: remindDays, giftTask: giftTask ?? false
        )
    }
}

struct OccasionWrite: Encodable {
    let familyId: UUID
    let name: String
    let kind: String
    let month: Int
    let day: Int
    let birthYear: Int?
    let remindDays: Int
    let giftTask: Bool

    enum CodingKeys: String, CodingKey {
        case name, kind, month, day
        case familyId = "family_id"
        case birthYear = "birth_year"
        case remindDays = "remind_days"
        case giftTask = "gift_task"
    }

    /// `birth_year` is sent as null on purpose when it is empty, so that a year can be taken away again.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(familyId, forKey: .familyId)
        try container.encode(name, forKey: .name)
        try container.encode(kind, forKey: .kind)
        try container.encode(month, forKey: .month)
        try container.encode(day, forKey: .day)
        try container.encode(birthYear, forKey: .birthYear)
        try container.encode(remindDays, forKey: .remindDays)
        try container.encode(giftTask, forKey: .giftTask)
    }
}

private struct OccasionDaysParams: Encodable {
    let days: Int?

    /// `null` is sent on purpose: "no wish of my own" must reach the function as an argument.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(days, forKey: .days)
    }

    enum CodingKeys: String, CodingKey { case days }
}

private struct OccasionDaysRow: Decodable {
    let occasionDays: Int?

    enum CodingKeys: String, CodingKey { case occasionDays = "occasion_days" }
}

extension SupabaseDataSource {
    /// This person's own number of days before, nil if none (or before the migration of step 2).
    func loadOccasionDays() async -> Int? {
        let rows: [OccasionDaysRow] = (try? await client.from("push_preferences")
            .select("occasion_days").limit(1).execute().value) ?? []
        return rows.first?.occasionDays
    }

    func setOccasionDays(_ days: Int?) async throws {
        try await client.rpc("set_occasion_days", params: OccasionDaysParams(days: days)).execute()
    }

    /// The occasions. An extra: without the table the app still works, with no occasions.
    func loadOccasions() async -> [Occasion] {
        let full: [OccasionRow]? = try? await client.from("family_occasions")
            .select("id,name,kind,month,day,birth_year,remind_days,gift_task").execute().value
        if let full { return full.map { $0.makeOccasion() } }
        // Before the migration of step 2 the column for the gift task does not exist yet.
        let rows: [OccasionRow] = (try? await client.from("family_occasions")
            .select("id,name,kind,month,day,birth_year,remind_days").execute().value) ?? []
        return rows.map { $0.makeOccasion() }
    }

    func saveOccasion(_ draft: OccasionDraft) async throws {
        let write = OccasionWrite(
            familyId: try await familyId(), name: draft.cleanName, kind: draft.kind.rawValue, month: draft.month,
            day: draft.day, birthYear: draft.year, remindDays: draft.remindDays,
            giftTask: draft.wantsGiftTask
        )
        if let id = draft.id {
            try await client.from("family_occasions").update(write).eq("id", value: id).execute()
        } else {
            try await client.from("family_occasions").insert(write).execute()
        }
    }

    func deleteOccasion(id: String) async throws {
        try await client.from("family_occasions").delete().eq("id", value: id).execute()
    }
}
