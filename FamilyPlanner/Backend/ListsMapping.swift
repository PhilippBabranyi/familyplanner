import Foundation
import Supabase

struct CustomListRow: Decodable {
    let id: UUID
    let name: String
    let kind: String?

    static let columns = "id,name,kind"

    func makeList() -> CustomList {
        CustomList(id: id.uuidString, name: name, kind: CustomListKind(databaseValue: kind))
    }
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

struct CustomListItemChange: Encodable {
    let name: String
    let quantity: String
    let note: String
    let section: String
    let assignee: String?

    // The assignee is written even when empty, so that "nobody" can be set again.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(quantity, forKey: .quantity)
        try container.encode(note, forKey: .note)
        try container.encode(section, forKey: .section)
        try container.encode(assignee, forKey: .assignee)
    }

    enum CodingKeys: String, CodingKey { case name, quantity, note, section, assignee }
}

struct NewCustomListRow: Encodable {
    let familyId: UUID
    let name: String
    let kind: String

    enum CodingKeys: String, CodingKey {
        case familyId = "family_id"
        case name, kind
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
            .select(CustomListRow.columns).order("created_at").execute().value
        return rows.map { $0.makeList() }
    }

    func createList(name: String, kind: CustomListKind) async throws -> CustomList {
        let row: CustomListRow = try await client.from("custom_lists")
            .insert(NewCustomListRow(familyId: try await familyId(), name: name, kind: kind.databaseValue))
            .select(CustomListRow.columns).single().execute().value
        return row.makeList()
    }

    func setListKind(id: String, kind: CustomListKind) async throws {
        try await client.from("custom_lists").update(["kind": kind.databaseValue]).eq("id", value: id).execute()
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

    func updateListItem(id: String, draft: CustomListItemDraft) async throws {
        let change = CustomListItemChange(
            name: draft.name, quantity: draft.quantity, note: draft.note, section: draft.section,
            assignee: draft.assigneeId
        )
        try await client.from("custom_list_items").update(change).eq("id", value: id).execute()
    }

    func setListItemDone(id: String, done: Bool) async throws {
        try await client.from("custom_list_items").update(["done": done]).eq("id", value: id).execute()
    }

    func deleteListItem(id: String) async throws {
        try await client.from("custom_list_items").delete().eq("id", value: id).execute()
    }
}

extension FamilyDataSource {
    // Sources without lists (tests) cannot change a list.
    func setListKind(id: String, kind: CustomListKind) async throws { throw DataSourceError.unsupported }
}
