import Foundation

// The drop-off functions of the data sources that are not the database: the defaults (tests) and the demo.

extension FamilyDataSource {
    /// Sources without a drop-off (tests) cannot save one.
    func setDropoffTimes(_ times: [Weekday: TimeOfDay], remindMinutes: Int, child: String?) async throws {
        throw DataSourceError.unsupported
    }

    func setDropoffDriver(day: String, memberId: String?, child: String?) async throws {
        throw DataSourceError.unsupported
    }

    func setDropoffOverride(day: String, override: PickupOverride?, child: String?) async throws {
        throw DataSourceError.unsupported
    }

    func setDropoffDefaultDriver(memberId: String?, child: String?) async throws {
        throw DataSourceError.unsupported
    }
}

extension DemoDataSource {
    func setDropoffTimes(_ times: [Weekday: TimeOfDay], remindMinutes: Int, child: String?) async throws {
        calendar.dropoff.times = times
        calendar.dropoff.remindMinutes = remindMinutes
    }

    func setDropoffDriver(day: String, memberId: String?, child: String?) async throws {
        calendar.dropoff.drivers[day] = memberId
    }

    func setDropoffOverride(day: String, override: PickupOverride?, child: String?) async throws {
        calendar.dropoff.overrides[day] = override
    }

    func setDropoffDefaultDriver(memberId: String?, child: String?) async throws {
        calendar.dropoff.defaultDriver = memberId
    }
}
