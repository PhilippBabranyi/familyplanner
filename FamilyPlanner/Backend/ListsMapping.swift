import Foundation
import Supabase

struct CustomListRow: Decodable {
    let id: UUID
    let name: String
}

struct CustomListItemRow: Decodable {
    let id: UUID
    let name: String
    let quantity: String
    let note: String
    let section: String
    let assignee: String?
    let done: Bool

    static let columns = "id,name,quantity,note,section,assignee,done"

    func makeItem() -> CustomListItem {
        CustomListItem(
            id: id.uuidString, name: name, quantity: quantity, note: note, section: section,
            assigneeId: assignee, isDone: done
        )
    }
}

struct NewCustomListRow: Encodable {
    let familyId: UUID
    let name: String

    enum CodingKeys: String, CodingKey {
        case familyId = "family_id"
        case name
    }
}

struct NewCustomListItemRow: Encodable {
    let familyId: UUID
    let listId: UUID
    let name: String
    let quantity: String
    let note: String
    let section: String
    let assignee: String?

    enum CodingKeys: String, CodingKey {
        case familyId = "family_id"
        case listId = "list_id"
        case name, quantity, note, section, assignee
    }
}

extension SupabaseDataSource {
    func loadLists() async throws -> [CustomList] {
        let rows: [CustomListRow] = try await client.from("custom_lists")
            .select("id,name").order("created_at").execute().value
        return rows.map { CustomList(id: $0.id.uuidString, name: $0.name) }
    }

    func createList(name: String) async throws -> CustomList {
        let row: CustomListRow = try await client.from("custom_lists")
            .insert(NewCustomListRow(familyId: try await familyId(), name: name))
            .select("id,name").single().execute().value
        return CustomList(id: row.id.uuidString, name: row.name)
    }

    func deleteList(id: String) async throws {
        try await client.from("custom_lists").delete().eq("id", value: id).execute()
    }

    func loadListItems(listId: String) async throws -> [CustomListItem] {
        let rows: [CustomListItemRow] = try await client.from("custom_list_items")
            .select(CustomListItemRow.columns).eq("list_id", value: listId)
            .order("created_at").execute().value
        return rows.map { $0.makeItem() }
    }

    func addListItem(listId: String, draft: CustomListItemDraft) async throws -> CustomListItem {
        guard let list = UUID(uuidString: listId) else { throw DataSourceError.unsupported }
        let write = NewCustomListItemRow(
            familyId: try await familyId(), listId: list, name: draft.name, quantity: draft.quantity,
            note: draft.note, section: draft.section, assignee: draft.assigneeId
        )
        let row: CustomListItemRow = try await client.from("custom_list_items")
            .insert(write).select(CustomListItemRow.columns).single().execute().value
        return row.makeItem()
    }

    func setListItemDone(id: String, done: Bool) async throws {
        try await client.from("custom_list_items").update(["done": done]).eq("id", value: id).execute()
    }

    func deleteListItem(id: String) async throws {
        try await client.from("custom_list_items").delete().eq("id", value: id).execute()
    }
}
