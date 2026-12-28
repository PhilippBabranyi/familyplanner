import Foundation

// Database rows of the drop-off tables: dropoff_times, dropoff_drivers, dropoff_overrides and dropoff_settings.

struct DropoffTimeRow: Decodable {
    let weekday: Int
    let dropoffTime: String

    enum CodingKeys: String, CodingKey {
        case weekday
        case dropoffTime = "dropoff_time"
    }
}

struct DropoffTimeWrite: Encodable {
    let familyId: UUID
    let personId: UUID
    let weekday: Int
    let dropoffTime: String

    enum CodingKeys: String, CodingKey {
        case weekday
        case familyId = "family_id"
        case personId = "person_id"
        case dropoffTime = "dropoff_time"
    }
}

struct DropoffDriverRow: Decodable {
    let day: String
    let driver: UUID

    /// The id the app uses for this member (UUID.uuidString, upper case), so that the name can be found.
    var driverId: String { driver.uuidString }
}

struct DropoffDriverWrite: Encodable {
    let familyId: UUID
    let personId: UUID
    let day: String
    let driver: String

    enum CodingKeys: String, CodingKey {
        case day, driver
        case familyId = "family_id"
        case personId = "person_id"
    }
}

struct DropoffOverrideRow: Decodable {
    let day: String
    /// Nil means that there is no drop-off on that day.
    let dropoffTime: String?

    enum CodingKeys: String, CodingKey {
        case day
        case dropoffTime = "dropoff_time"
    }

    var override: PickupOverride {
        dropoffTime.flatMap { TimeOfDay(databaseValue: $0) }.map { .time($0) } ?? .cancelled
    }
}

struct DropoffOverrideWrite: Encodable {
    let familyId: UUID
    let personId: UUID
    let day: String
    let dropoffTime: String?

    enum CodingKeys: String, CodingKey {
        case day
        case familyId = "family_id"
        case personId = "person_id"
        case dropoffTime = "dropoff_time"
    }

    /// A missing time is written as null: that is how "no drop-off on this day" is stored.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(familyId, forKey: .familyId)
        try container.encode(personId, forKey: .personId)
        try container.encode(day, forKey: .day)
        try container.encode(dropoffTime, forKey: .dropoffTime)
    }
}

struct DropoffSettingsRow: Decodable {
    let defaultDriver: UUID?
    let remindMinutes: Int

    enum CodingKeys: String, CodingKey {
        case defaultDriver = "default_driver"
        case remindMinutes = "remind_minutes"
    }

    var driverId: String? { defaultDriver?.uuidString }
}

/// The reminder lead time only: the standing driver of the row stays as it is.
struct DropoffRemindWrite: Encodable {
    let familyId: UUID
    let personId: UUID
    let remindMinutes: Int

    enum CodingKeys: String, CodingKey {
        case familyId = "family_id"
        case personId = "person_id"
        case remindMinutes = "remind_minutes"
    }
}

/// The standing driver only (nil = nobody, written as null): the lead time of the row stays as it is.
struct DropoffStandingWrite: Encodable {
    let familyId: UUID
    let personId: UUID
    let defaultDriver: String?

    enum CodingKeys: String, CodingKey {
        case familyId = "family_id"
        case personId = "person_id"
        case defaultDriver = "default_driver"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(familyId, forKey: .familyId)
        try container.encode(personId, forKey: .personId)
        try container.encode(defaultDriver, forKey: .defaultDriver)
    }
}
