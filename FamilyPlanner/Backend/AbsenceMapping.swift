import Foundation
import Supabase

struct AbsenceRow: Decodable {
    let id: UUID
    let label: String
    let startsOn: String
    let endsOn: String
    let people: [String]

    enum CodingKeys: String, CodingKey {
        case id, label, people
        case startsOn = "starts_on"
        case endsOn = "ends_on"
    }

    func makeAbsence() -> Absence {
        Absence(id: id.uuidString, label: label, startsOn: startsOn, endsOn: endsOn, people: Set(people))
    }
}

struct AbsenceWrite: Encodable {
    let familyId: UUID
    let label: String
    let startsOn: String
    let endsOn: String
    let people: [String]

    enum CodingKeys: String, CodingKey {
        case label, people
        case familyId = "family_id"
        case startsOn = "starts_on"
        case endsOn = "ends_on"
    }
}

extension SupabaseDataSource {
    /// The absences. An extra: without the table the week still loads, with no absences.
    func loadAbsences() async -> [Absence] {
        let rows: [AbsenceRow] = (try? await client.from("absences")
            .select("id,label,starts_on,ends_on,people").execute().value) ?? []
        return rows.map { $0.makeAbsence() }
    }

    func saveAbsence(_ draft: AbsenceDraft) async throws {
        let write = AbsenceWrite(
            familyId: try await familyId(), label: draft.label, startsOn: draft.startsOn, endsOn: draft.endsOn,
            people: draft.people.sorted()
        )
        if let id = draft.id {
            try await client.from("absences").update(write).eq("id", value: id).execute()
        } else {
            try await client.from("absences").insert(write).execute()
        }
    }

    func deleteAbsence(id: String) async throws {
        try await client.from("absences").delete().eq("id", value: id).execute()
    }
}

private struct FamilyPlaceRow: Decodable {
    let name: String
    let search: String
}

extension SupabaseDataSource {
    /// The places of the family ("Zuhause", "Schule"). An extra: without the table there is simply no weather.
    func loadPlaces() async -> [FamilyPlace] {
        let rows: [FamilyPlaceRow] = (try? await client.from("family_places")
            .select("name,search").execute().value) ?? []
        return rows.map { FamilyPlace(name: $0.name, search: $0.search) }
    }
}
