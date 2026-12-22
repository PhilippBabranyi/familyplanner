import Foundation
import Supabase

/// What the Edge Function `text-intake` answers.
struct TextIntakeAnswer: Decodable {
    let saved: Int
    let nothingToDo: Bool
}

/// The body for a photo: the picture as base64, nothing else.
struct PhotoIntakeBody: Encodable {
    struct Image: Encodable {
        let mediaType: String
        let data: String
    }

    let image: Image
    /// Set for a recipe: the function only reads it and hands it back.
    var recipe: Bool?

    init(jpeg: Data, recipe: Bool? = nil) {
        image = Image(mediaType: "image/jpeg", data: jpeg.base64EncodedString())
        self.recipe = recipe
    }
}

extension SupabaseDataSource {
    func submitPhoto(_ jpeg: Data) async throws -> TextIntakeResult {
        let answer: TextIntakeAnswer = try await client.functions.invoke(
            "text-intake", options: FunctionInvokeOptions(body: PhotoIntakeBody(jpeg: jpeg))
        )
        return answer.nothingToDo ? .nothingToDo : .saved(answer.saved)
    }

    func readRecipe(_ jpeg: Data) async throws -> Recipe? {
        let answer: RecipeAnswer = try await client.functions.invoke(
            "text-intake", options: FunctionInvokeOptions(body: PhotoIntakeBody(jpeg: jpeg, recipe: true))
        )
        return answer.recipe
    }

    func sortList(kind: String, items: [ListSortItem]) async throws -> ListSortProposal? {
        let answer: ListSortAnswer = try await client.functions.invoke(
            "text-intake", options: FunctionInvokeOptions(body: ListSortBody(sortList: .init(kind: kind, items: items)))
        )
        return answer.sorted
    }

    func submitText(_ text: String) async throws -> TextIntakeResult {
        let answer: TextIntakeAnswer = try await client.functions.invoke(
            "text-intake", options: FunctionInvokeOptions(body: ["text": text])
        )
        return answer.nothingToDo ? .nothingToDo : .saved(answer.saved)
    }
}
