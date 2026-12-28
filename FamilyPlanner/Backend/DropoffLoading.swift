import Foundation
import Supabase

extension SupabaseDataSource {
    /// The drop-off data of one child. An extra: if it cannot be read (before its migration), the week still
    /// loads and the child simply has no drop-off.
    func loadDropoff(of child: PickupChild, into data: inout CalendarData) async {
        let id = child.id
        async let timeRowsRequest: [DropoffTimeRow] = (try? await client.from("dropoff_times")
            .select("weekday,dropoff_time").eq("person_id", value: id)
            .execute().value) ?? []
        async let driverRowsRequest: [DropoffDriverRow] = (try? await client.from("dropoff_drivers")
            .select("day,driver").eq("person_id", value: id)
            .execute().value) ?? []
        async let overrideRowsRequest: [DropoffOverrideRow] = (try? await client.from("dropoff_overrides")
            .select("day,dropoff_time").eq("person_id", value: id)
            .execute().value) ?? []
        async let settingsRowsRequest: [DropoffSettingsRow] = (try? await client.from("dropoff_settings")
            .select("default_driver,remind_minutes").eq("person_id", value: id)
            .execute().value) ?? []
        let (timeRows, driverRows) = await (timeRowsRequest, driverRowsRequest)
        let (overrideRows, settingsRows) = await (overrideRowsRequest, settingsRowsRequest)
        var loaded = DropoffData()
        for row in timeRows {
            if let day = Weekday(rawValue: row.weekday), let time = TimeOfDay(databaseValue: row.dropoffTime) {
                loaded.times[day] = time
            }
        }
        loaded.drivers = Dictionary(driverRows.map { ($0.day, $0.driverId) }, uniquingKeysWith: { _, last in last })
        loaded.overrides = Dictionary(overrideRows.map { ($0.day, $0.override) }, uniquingKeysWith: { _, last in last })
        loaded.defaultDriver = settingsRows.first?.driverId
        loaded.remindMinutes = settingsRows.first?.remindMinutes ?? 30
        data.dropoff = loaded
    }

    func setDropoffTimes(_ times: [Weekday: TimeOfDay], remindMinutes: Int, child: String?) async throws {
        let family = try await familyId()
        let person = try await pickupChildId(child)
        let rows = times.map {
            DropoffTimeWrite(
                familyId: family, personId: person, weekday: $0.key.rawValue, dropoffTime: $0.value.databaseValue
            )
        }
        if !rows.isEmpty {
            try await client.from("dropoff_times")
                .upsert(rows, onConflict: "family_id,person_id,weekday").execute()
        }
        for day in Weekday.allCases where times[day] == nil {
            try await client.from("dropoff_times").delete()
                .eq("person_id", value: person.uuidString).eq("weekday", value: day.rawValue).execute()
        }
        let remind = DropoffRemindWrite(familyId: family, personId: person, remindMinutes: remindMinutes)
        try await client.from("dropoff_settings").upsert(remind, onConflict: "family_id,person_id").execute()
    }

    func setDropoffDriver(day: String, memberId: String?, child: String?) async throws {
        let person = try await pickupChildId(child)
        guard let memberId else {
            try await client.from("dropoff_drivers").delete()
                .eq("person_id", value: person.uuidString).eq("day", value: day).execute()
            return
        }
        guard let driver = UUID(uuidString: memberId) else { return }
        let write = DropoffDriverWrite(
            familyId: try await familyId(), personId: person, day: day, driver: driver.uuidString.lowercased()
        )
        try await client.from("dropoff_drivers").upsert(write, onConflict: "family_id,person_id,day").execute()
    }

    func setDropoffOverride(day: String, override: PickupOverride?, child: String?) async throws {
        let person = try await pickupChildId(child)
        guard let override else {
            try await client.from("dropoff_overrides").delete()
                .eq("person_id", value: person.uuidString).eq("day", value: day).execute()
            return
        }
        var time: String?
        if case let .time(value) = override { time = value.databaseValue }
        let write = DropoffOverrideWrite(familyId: try await familyId(), personId: person, day: day, dropoffTime: time)
        try await client.from("dropoff_overrides").upsert(write, onConflict: "family_id,person_id,day").execute()
    }

    func setDropoffDefaultDriver(memberId: String?, child: String?) async throws {
        let person = try await pickupChildId(child)
        let driver = memberId.flatMap { UUID(uuidString: $0) }?.uuidString.lowercased()
        let write = DropoffStandingWrite(familyId: try await familyId(), personId: person, defaultDriver: driver)
        try await client.from("dropoff_settings").upsert(write, onConflict: "family_id,person_id").execute()
    }
}
