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

    init(jpeg: Data) {
        image = Image(mediaType: "image/jpeg", data: jpeg.base64EncodedString())
    }
}

extension SupabaseDataSource {
    func submitPhoto(_ jpeg: Data) async throws -> TextIntakeResult {
        let answer: TextIntakeAnswer = try await client.functions.invoke(
            "text-intake", options: FunctionInvokeOptions(body: PhotoIntakeBody(jpeg: jpeg))
        )
        return answer.nothingToDo ? .nothingToDo : .saved(answer.saved)
    }

    func submitText(_ text: String) async throws -> TextIntakeResult {
        let answer: TextIntakeAnswer = try await client.functions.invoke(
            "text-intake", options: FunctionInvokeOptions(body: ["text": text])
        )
        return answer.nothingToDo ? .nothingToDo : .saved(answer.saved)
    }
}
