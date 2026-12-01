import Foundation

// Database rows of the pickup tables: pickup_times, pickup_drivers and pickup_overrides.

struct PickupRow: Decodable {
    let weekday: Int
    let pickupTime: String

    enum CodingKeys: String, CodingKey {
        case weekday
        case pickupTime = "pickup_time"
    }
}

struct PickupWrite: Encodable {
    let familyId: UUID
    let personId: UUID
    let weekday: Int
    let pickupTime: String

    enum CodingKeys: String, CodingKey {
        case familyId = "family_id"
        case personId = "person_id"
        case weekday
        case pickupTime = "pickup_time"
    }
}

struct PickupReminderRow: Decodable {
    let remindMinutes: Int
    let alarmMinutes: Int?

    enum CodingKeys: String, CodingKey {
        case remindMinutes = "remind_minutes"
        case alarmMinutes = "alarm_minutes"
    }
}

/// Sets (or, with nil, clears) the alarm lead time of a child's pickup.
struct AlarmMinutesWrite: Encodable {
    let alarmMinutes: Int?

    enum CodingKeys: String, CodingKey {
        case alarmMinutes = "alarm_minutes"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(alarmMinutes, forKey: .alarmMinutes)
    }
}

struct PickupDriverRow: Decodable {
    let day: String
    let driver: UUID

    /// The id the app uses for this member (UUID.uuidString, upper case), so that the name can be found.
    var driverId: String { driver.uuidString }
}

struct PickupDriverWrite: Encodable {
    let familyId: UUID
    let personId: UUID
    let day: String
    let driver: String

    enum CodingKeys: String, CodingKey {
        case familyId = "family_id"
        case personId = "person_id"
        case day
        case driver
    }
}

struct PickupOverrideRow: Decodable {
    let day: String
    /// Nil means that there is no pickup on that day.
    let pickupTime: String?

    enum CodingKeys: String, CodingKey {
        case day
        case pickupTime = "pickup_time"
    }

    var override: PickupOverride {
        pickupTime.flatMap { TimeOfDay(databaseValue: $0) }.map { .time($0) } ?? .cancelled
    }
}

struct PickupOverrideWrite: Encodable {
    let familyId: UUID
    let personId: UUID
    let day: String
    let pickupTime: String?

    enum CodingKeys: String, CodingKey {
        case familyId = "family_id"
        case personId = "person_id"
        case day
        case pickupTime = "pickup_time"
    }

    /// A missing time is written as null: that is how "no pickup on this day" is stored.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(familyId, forKey: .familyId)
        try container.encode(personId, forKey: .personId)
        try container.encode(day, forKey: .day)
        try container.encode(pickupTime, forKey: .pickupTime)
    }
}

struct PickupNoteRow: Decodable {
    let weekday: Int
    let validFrom: String
    let note: String

    enum CodingKeys: String, CodingKey {
        case weekday, note
        case validFrom = "valid_from"
    }

    var model: PickupNote? {
        Weekday(rawValue: weekday).map { PickupNote(weekday: $0, validFrom: validFrom, note: note) }
    }
}

struct PickupNoteWrite: Encodable {
    let familyId: UUID
    let personId: UUID
    let weekday: Int
    let validFrom: String
    let note: String

    enum CodingKeys: String, CodingKey {
        case weekday, note
        case familyId = "family_id"
        case personId = "person_id"
        case validFrom = "valid_from"
    }
}

struct PickupNoteOverrideRow: Decodable {
    let day: String
    let note: String
}

struct PickupNoteOverrideWrite: Encodable {
    let familyId: UUID
    let personId: UUID
    let day: String
    let note: String

    enum CodingKeys: String, CodingKey {
        case day, note
        case familyId = "family_id"
        case personId = "person_id"
    }
}

/// A person of the household that has a pickup (`household_people.has_pickup`).
struct PickupChildRow: Decodable {
    let id: UUID
    let displayName: String

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
    }

    var model: PickupChild { PickupChild(id: id.uuidString, name: displayName) }
}
