import Foundation
import Supabase

struct CashReadyRow: Decodable {
    let sourceId: UUID
    let onDate: String

    enum CodingKeys: String, CodingKey {
        case sourceId = "source_id"
        case onDate = "on_date"
    }

    /// The id of the week entry this mark belongs to.
    var entryId: String { "\(sourceId.uuidString)-\(onDate)" }
}

struct CashReadyWrite: Encodable {
    let familyId: UUID
    let sourceId: UUID
    let onDate: String

    enum CodingKeys: String, CodingKey {
        case familyId = "family_id"
        case sourceId = "source_id"
        case onDate = "on_date"
    }
}

extension SupabaseDataSource {
    /// The entries whose cash is at hand. An extra: without the table the week still loads, with no marks.
    func loadCashReady() async -> Set<String> {
        let rows: [CashReadyRow] = (try? await client.from("cash_ready")
            .select("source_id,on_date").execute().value) ?? []
        return Set(rows.map(\.entryId))
    }

    func setCashReady(sourceId: String, day: String, ready: Bool) async throws {
        guard let source = UUID(uuidString: sourceId) else { return }
        if ready {
            let write = CashReadyWrite(familyId: try await familyId(), sourceId: source, onDate: day)
            try await client.from("cash_ready").upsert(write, onConflict: "family_id,source_id,on_date").execute()
        } else {
            try await client.from("cash_ready").delete()
                .eq("source_id", value: source.uuidString).eq("on_date", value: day).execute()
        }
    }
}
