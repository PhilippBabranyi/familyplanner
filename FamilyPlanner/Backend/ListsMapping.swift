import Foundation
import Supabase

struct CustomListRow: Decodable {
    let id: UUID
    let name: String
    let kind: String?
    let archivedAt: String?

    static let columns = "id,name,kind,archived_at"

    enum CodingKeys: String, CodingKey {
        case id, name, kind
        case archivedAt = "archived_at"
    }

    func makeList() -> CustomList {
        CustomList(
            id: id.uuidString, name: name, kind: CustomListKind(databaseValue: kind), isArchived: archivedAt != nil
        )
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

/// An open item, reduced to the list it is on.
struct OpenListItemRow: Decodable {
    let listId: UUID

    static let columns = "list_id"

    enum CodingKeys: String, CodingKey {
        case listId = "list_id"
    }

    /// The number of rows by list, with the ids as the app writes them.
    static func counts(_ rows: [OpenListItemRow]) -> [String: Int] {
        rows.reduce(into: [:]) { $0[$1.listId.uuidString, default: 0] += 1 }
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

/// Archiving sets the time, opening again writes null (an optional would be left out of the request).
struct ListArchiveChange: Encodable {
    let archivedAt: String?

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(archivedAt, forKey: .archivedAt)
    }

    enum CodingKeys: String, CodingKey { case archivedAt = "archived_at" }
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

    func renameList(id: String, name: String) async throws {
        try await client.from("custom_lists").update(["name": name]).eq("id", value: id).execute()
    }

    func setListArchived(id: String, archived: Bool) async throws {
        let change = ListArchiveChange(archivedAt: archived ? ISO8601DateFormatter().string(from: Date()) : nil)
        try await client.from("custom_lists").update(change).eq("id", value: id).execute()
    }

    func deleteList(id: String) async throws {
        try await client.from("custom_lists").delete().eq("id", value: id).execute()
    }

    func loadListItems(listId: String) async throws -> [CustomListItem] {
        let rows: [CustomListItemRow] = try await client.from("custom_list_items")
            .select(CustomListItemRow.columns).eq("list_id", value: listId)
            .order("position").order("created_at").execute().value
        return rows.map { $0.makeItem() }
    }

    /// One request for all lists: only the list of every open item is asked for.
    func loadOpenListItemCounts() async throws -> [String: Int] {
        let rows: [OpenListItemRow] = try await client.from("custom_list_items")
            .select(OpenListItemRow.columns).eq("done", value: false).execute().value
        return OpenListItemRow.counts(rows)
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

    func placeListItems(_ placements: [ListItemPlacement]) async throws {
        try await client.rpc("place_list_items", params: ["p_items": placements]).execute()
    }
}

/// Where an item belongs: the order of the array is the order of the list.
struct ListItemPlacement: Codable, Equatable {
    let id: String
    let section: String
}
