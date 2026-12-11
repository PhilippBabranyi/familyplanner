import Foundation
import Supabase

struct ShoppingItemChange: Encodable {
    let name: String
    let quantity: String
    let category: String
}

extension SupabaseDataSource {
    func updateShoppingItem(id: String, draft: ShoppingItemDraft) async throws {
        let change = ShoppingItemChange(
            name: draft.name, quantity: draft.quantity, category: draft.group.databaseValue
        )
        try await client.from("shopping_items").update(change).eq("id", value: id).execute()
    }

    func deleteShoppingItem(id: String) async throws {
        try await client.from("shopping_items").delete().eq("id", value: id).execute()
    }

    func renameList(id: String, name: String) async throws {
        try await client.from("custom_lists").update(["name": name]).eq("id", value: id).execute()
    }
}
