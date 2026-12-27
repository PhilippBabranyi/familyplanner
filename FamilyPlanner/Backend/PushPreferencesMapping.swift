import Foundation

/// The own row of `push_preferences` as the database sends it. No row at all means that everything is on.
struct PushPreferencesRow: Decodable {
    let morning: Bool
    let evening: Bool
    let entries: Bool
    let pickup: Bool
    let recap: Bool
    /// Missing when the database does not have the column yet: then it counts as on.
    var events: Bool?
    var tasks: Bool?
    var occasions: Bool?

    func makePreferences() -> PushPreferences {
        let flags: [(PushKind, Bool)] = [
            (.morning, morning), (.evening, evening), (.entries, entries), (.pickup, pickup),
            (.events, events ?? true), (.tasks, tasks ?? true),
            (.occasions, occasions ?? true), (.recap, recap)
        ]
        return PushPreferences(off: Set(flags.filter { !$0.1 }.map(\.0)))
    }
}

private struct PushPreferenceParams: Encodable {
    let kind: String
    let enabled: Bool
}

extension SupabaseDataSource {
    func loadPushPreferences() async throws -> PushPreferences {
        let rows: [PushPreferencesRow] = try await client.from("push_preferences")
            .select("morning,evening,entries,pickup,recap,events,tasks,occasions")
            .limit(1)
            .execute().value
        return rows.first?.makePreferences() ?? PushPreferences()
    }

    func setPushPreference(kind: PushKind, enabled: Bool) async throws {
        try await client.rpc("set_push_preference", params: PushPreferenceParams(kind: kind.rawValue, enabled: enabled))
            .execute()
    }
}
