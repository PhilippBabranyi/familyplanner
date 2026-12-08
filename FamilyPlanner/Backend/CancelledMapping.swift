import Foundation
import Supabase

struct CancelledRow: Decodable {
    let itemId: UUID
    let onDate: String

    enum CodingKeys: String, CodingKey {
        case itemId = "item_id"
        case onDate = "on_date"
    }

    /// The id of the week entry this mark belongs to.
    var entryId: String { "\(itemId.uuidString)-\(onDate)" }
}

struct CancelledWrite: Encodable {
    let familyId: UUID
    let itemId: UUID
    let onDate: String

    enum CodingKeys: String, CodingKey {
        case familyId = "family_id"
        case itemId = "item_id"
        case onDate = "on_date"
    }
}

extension SupabaseDataSource {
    /// The cancelled appointments. An extra: without the table the week still loads, with no marks.
    func loadCancelled() async -> Set<String> {
        let rows: [CancelledRow] = (try? await client.from("calendar_cancellations")
            .select("item_id,on_date").execute().value) ?? []
        return Set(rows.map(\.entryId))
    }

    func setCancelled(itemId: String, day: String, cancelled: Bool) async throws {
        guard let item = UUID(uuidString: itemId) else { return }
        if cancelled {
            let write = CancelledWrite(familyId: try await familyId(), itemId: item, onDate: day)
            try await client.from("calendar_cancellations")
                .upsert(write, onConflict: "family_id,item_id,on_date").execute()
        } else {
            try await client.from("calendar_cancellations").delete()
                .eq("item_id", value: item.uuidString).eq("on_date", value: day).execute()
        }
    }
}
