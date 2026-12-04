import Foundation
import Supabase

/// What the Edge Function `text-intake` answers.
struct TextIntakeAnswer: Decodable {
    let saved: Int
    let nothingToDo: Bool
}

extension SupabaseDataSource {
    func submitText(_ text: String) async throws -> TextIntakeResult {
        let answer: TextIntakeAnswer = try await client.functions.invoke(
            "text-intake", options: FunctionInvokeOptions(body: ["text": text])
        )
        return answer.nothingToDo ? .nothingToDo : .saved(answer.saved)
    }
}
