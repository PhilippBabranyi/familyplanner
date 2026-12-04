import Foundation

/// The single `digest_status` row as the database sends it.
struct DigestStatusRow: Decodable {
    let lastRunAt: String?
    let lastSentAt: String?
    let lastErrorAt: String?
    let lastError: String?

    enum CodingKeys: String, CodingKey {
        case lastRunAt = "last_run_at"
        case lastSentAt = "last_sent_at"
        case lastErrorAt = "last_error_at"
        case lastError = "last_error"
    }

    func makeStatus() -> DigestStatus {
        DigestStatus(
            lastRunAt: lastRunAt.flatMap(Self.parse),
            lastSentAt: lastSentAt.flatMap(Self.parse),
            lastErrorAt: lastErrorAt.flatMap(Self.parse),
            lastError: lastError
        )
    }

    /// Postgres sends fractional seconds; the plain formatter would reject them.
    static func parse(_ text: String) -> Date? {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return withFraction.date(from: text) ?? ISO8601DateFormatter().date(from: text)
    }
}

/// The time column of the newest `inbox_items` row.
struct LastMailRow: Decodable {
    let receivedAt: String

    enum CodingKeys: String, CodingKey { case receivedAt = "received_at" }
}

extension SupabaseDataSource {
    func loadDigestStatus() async throws -> DigestStatus? {
        let rows: [DigestStatusRow] = try await client.from("digest_status")
            .select("last_run_at,last_sent_at,last_error_at,last_error")
            .limit(1)
            .execute().value
        return rows.first?.makeStatus()
    }

    func loadLastMailAt() async throws -> Date? {
        let rows: [LastMailRow] = try await client.from("inbox_items")
            .select("received_at")
            .order("received_at", ascending: false)
            .limit(1)
            .execute().value
        return rows.first.flatMap { DigestStatusRow.parse($0.receivedAt) }
    }
}
