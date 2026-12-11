import Foundation
import Supabase

private struct ArchiveWrite: Encodable {
    let archivedAt: String

    enum CodingKeys: String, CodingKey {
        case archivedAt = "archived_at"
    }
}

extension SupabaseDataSource {
    func archiveDoneTasks() async throws {
        let now = ISO8601DateFormatter().string(from: Date())
        try await client.from("tasks")
            .update(ArchiveWrite(archivedAt: now))
            .eq("status", value: "done")
            .is("archived_at", value: nil)
            .execute()
    }
}

extension SupabaseDataSource {
    func loadTaskRows() async throws -> [TaskRow] {
        if let rows: [TaskRow] = try? await client.from("tasks")
            .select(TaskRow.columnsWithNote).order("created_at").execute().value {
            taskNotesAvailable = true
            return rows
        }
        taskNotesAvailable = false
        return try await client.from("tasks").select(TaskRow.columns).order("created_at").execute().value
    }
}
