import XCTest
@testable import FamilyPlanner

/// "On the way to school it works like the pickup: a time per weekday, who brings Kim, a change for one day,
/// holidays and absences. And I do not have to enter myself every day." All people are invented.
final class DropoffTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    private let kim = PickupChild(id: "KIM", name: "Kim")
    /// The week of Monday 23 November 2026.
    private lazy var monday = WeekBuilder.date(fromISO: "2026-11-23", calendar: calendar) ?? Date()

    private func data(
        times: [Weekday: TimeOfDay]? = nil, standing: String? = "alex", extra: (inout CalendarData) -> Void = { _ in }
    ) -> CalendarData {
        var data = CalendarData(child: kim)
        data.dropoff.times = times ?? [
            .monday: .at(8, 30), .tuesday: .at(8, 30), .wednesday: .at(8, 30), .thursday: .at(8, 30),
            .friday: .at(8, 30)
        ]
        data.dropoff.defaultDriver = standing
        extra(&data)
        return data
    }

    private func plan(_ data: CalendarData) -> WeekPlan {
        DropoffPlan.make(data: data, weekStart: monday, calendar: calendar)
    }

    func testTheWeekHasAnEightThirtyDropoffOnSchoolDays() {
        let week = plan(data())
        XCTAssertEqual(week.pickupTime(on: .monday), .at(8, 30))
        XCTAssertEqual(week.pickupTime(on: .friday), .at(8, 30))
        XCTAssertNil(week.pickupTime(on: .saturday))
        XCTAssertNil(week.pickupTime(on: .sunday))
    }

    func testTheStandingDriverBringsTheChildOnEveryDay() {
        let week = plan(data())
        for day in [Weekday.monday, .tuesday, .wednesday, .thursday, .friday] {
            XCTAssertEqual(week.availableDriver(on: day), "alex")
            XCTAssertEqual(week.pickupMark(on: day), .assigned)
        }
    }

    func testADriverEnteredForADayBeatsTheStandingDriver() {
        let week = plan(data { $0.dropoff.drivers["2026-11-25"] = "sam" })
        XCTAssertEqual(week.availableDriver(on: .wednesday), "sam")
        XCTAssertEqual(week.availableDriver(on: .thursday), "alex")
    }

    func testWithoutAStandingDriverTheDayIsOpen() {
        let week = plan(data(standing: nil))
        XCTAssertNil(week.availableDriver(on: .monday))
        XCTAssertEqual(week.pickupMark(on: .monday), .open)
    }

    func testAChangedTimeMarksTheDayAsChanged() {
        let week = plan(data { $0.dropoff.overrides["2026-11-24"] = .time(.at(8, 0)) })
        XCTAssertEqual(week.pickupTime(on: .tuesday), .at(8, 0))
        XCTAssertEqual(week.pickupMark(on: .tuesday), .changed)
        XCTAssertEqual(week.pickupTime(on: .wednesday), .at(8, 30))
    }

    func testACancelledDayHasNoDropoff() {
        let week = plan(data { $0.dropoff.overrides["2026-11-24"] = .cancelled })
        XCTAssertNil(week.pickupTime(on: .tuesday))
        XCTAssertEqual(week.pickupMark(on: .tuesday), .changed)
    }

    func testHolidaysHaveNoDropoff() {
        let holiday = Holiday(id: "h", name: "Test", startsOn: "2026-11-25", endsOn: "2026-11-26")
        let week = plan(data { $0.holidays = [holiday] })
        XCTAssertNil(week.pickupTime(on: .wednesday))
        XCTAssertNil(week.pickupTime(on: .thursday))
        XCTAssertEqual(week.pickupTime(on: .friday), .at(8, 30))
    }

    func testAChildThatIsAwayHasNoDropoff() {
        let away = Absence(
            id: "a", label: "Trip", startsOn: "2026-11-24", endsOn: "2026-11-24", people: ["person:KIM"]
        )
        let week = plan(data { $0.absences = [away] })
        XCTAssertNil(week.pickupTime(on: .tuesday))
    }

    func testAStandingDriverWhoIsAwayMakesTheDayOpenAgain() {
        let away = Absence(id: "a", label: "Trip", startsOn: "2026-11-24", endsOn: "2026-11-24", people: ["alex"])
        let week = plan(data { $0.absences = [away] })
        XCTAssertNil(week.availableDriver(on: .tuesday))
        XCTAssertEqual(week.pickupMark(on: .tuesday), .open)
        XCTAssertEqual(week.availableDriver(on: .wednesday), "alex")
    }

    func testThePickupIsUntouchedByTheDropoff() {
        var both = data()
        both.pickups = [.monday: .at(15, 20)]
        both.pickupDrivers["2026-11-23"] = "sam"
        let pickup = WeekBuilder.plan(data: both, weekStart: monday, calendar: calendar)
        XCTAssertEqual(pickup.pickupTime(on: .monday), .at(15, 20))
        XCTAssertNil(pickup.pickupTime(on: .tuesday))
        XCTAssertEqual(pickup.availableDriver(on: .monday), "sam")
        XCTAssertEqual(plan(both).pickupTime(on: .monday), .at(8, 30))
    }

    func testTheDropoffViewKeepsNoPickupNotes() {
        var withNotes = data()
        withNotes.pickupNotes = [PickupNote(weekday: .monday, validFrom: "2026-01-01", note: "Buch")]
        XCTAssertTrue(plan(withNotes).bringByDay.isEmpty)
    }

    func testTheLabelNamesTheChild() {
        XCTAssertEqual(DropoffPlan.label(of: kim), "Wegbringen Kim")
        XCTAssertEqual(DropoffPlan.label(of: nil), "Wegbringen")
    }

    func testTheSheetStartsWithMondayToFridayAtEightThirtyWhenNothingIsStored() {
        let shown = DropoffSheet.state(of: DropoffData())
        XCTAssertEqual(shown.enabled, [.monday, .tuesday, .wednesday, .thursday, .friday])
        XCTAssertEqual(shown.remind, 30)
        XCTAssertNil(shown.driver)
        XCTAssertEqual(FormDates.time(from: shown.times[.monday] ?? Date()), .at(8, 30))
    }

    func testTheSheetShowsWhatIsStored() {
        var stored = DropoffData()
        stored.times = [.tuesday: .at(8, 0)]
        stored.defaultDriver = "alex"
        stored.remindMinutes = 45
        let shown = DropoffSheet.state(of: stored)
        XCTAssertEqual(shown.enabled, [.tuesday])
        XCTAssertEqual(FormDates.time(from: shown.times[.tuesday] ?? Date()), .at(8, 0))
        XCTAssertEqual(shown.remind, 45)
        XCTAssertEqual(shown.driver, "alex")
    }

    // MARK: Database rows

    func testTheRowsOfTheDatabaseAreReadAndWritten() throws {
        let overrideJSON = #"{"day":"2026-11-24","dropoff_time":null}"#
        let row = try JSONDecoder().decode(DropoffOverrideRow.self, from: Data(overrideJSON.utf8))
        XCTAssertEqual(row.override, .cancelled)
        let timed = try JSONDecoder().decode(
            DropoffOverrideRow.self, from: Data(#"{"day":"2026-11-24","dropoff_time":"08:00:00"}"#.utf8)
        )
        XCTAssertEqual(timed.override, .time(.at(8, 0)))
        let settings = try JSONDecoder().decode(
            DropoffSettingsRow.self,
            from: Data(#"{"default_driver":"00000000-0000-0000-0000-0000000000a1","remind_minutes":20}"#.utf8)
        )
        XCTAssertEqual(settings.remindMinutes, 20)
        XCTAssertEqual(settings.driverId, "00000000-0000-0000-0000-0000000000A1")
    }

    func testACancelledDayAndNoStandingDriverAreWrittenAsNull() throws {
        let day = DropoffOverrideWrite(familyId: UUID(), personId: UUID(), day: "2026-11-24", dropoffTime: nil)
        let dayObject = try JSONSerialization.jsonObject(with: JSONEncoder().encode(day)) as? [String: Any]
        XCTAssertTrue(dayObject?["dropoff_time"] is NSNull)
        let standing = DropoffStandingWrite(familyId: UUID(), personId: UUID(), defaultDriver: nil)
        let standingObject = try JSONSerialization.jsonObject(with: JSONEncoder().encode(standing)) as? [String: Any]
        XCTAssertTrue(standingObject?["default_driver"] is NSNull)
        XCTAssertNil(standingObject?["remind_minutes"], "the reminder of the row stays as it is")
    }

    func testTheReminderWriteLeavesTheStandingDriverAlone() throws {
        let write = DropoffRemindWrite(familyId: UUID(), personId: UUID(), remindMinutes: 20)
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(write)) as? [String: Any]
        XCTAssertEqual(object?["remind_minutes"] as? Int, 20)
        XCTAssertNil(object?["default_driver"])
    }
}

@MainActor
final class DropoffModelTests: XCTestCase {
    private func model() async -> WeekViewModel {
        let today = WeekBuilder.date(fromISO: "2026-11-24", calendar: WeekBuilder.calendar()) ?? Date()
        let model = WeekViewModel(source: DemoDataSource(), now: today)
        await model.load()
        return model
    }

    /// The ways to school and back that the week shows on a day.
    private func ways(_ model: WeekViewModel, _ day: Weekday) -> [DayWay] {
        (model.entries(ofWeek: model.shownWeekStart, at: model.today)[day] ?? []).compactMap { entry in
            if case let .way(way) = entry.kind { return way }
            return nil
        }
    }

    func testAChildWithoutDropoffTimesShowsNothing() async {
        let week = await model()
        XCTAssertFalse(ways(week, .tuesday).contains { $0.direction == .dropoff })
    }

    func testSavingTheTimesShowsTheDropoffEveryDay() async {
        let week = await model()
        let times: [Weekday: TimeOfDay] = [.monday: .at(8, 30), .tuesday: .at(8, 30)]
        let saved = await week.saveDropoffTimes(times, remindMinutes: 30)
        XCTAssertTrue(saved)
        XCTAssertTrue(ways(week, .monday).contains { $0.direction == .dropoff })
        XCTAssertFalse(ways(week, .wednesday).contains { $0.direction == .dropoff })
        XCTAssertEqual(week.shownDropoffPlan().pickupTime(on: .tuesday), .at(8, 30))
    }

    func testTheStandingDriverIsSavedAndCountsForTheDay() async {
        let week = await model()
        _ = await week.saveDropoffTimes([.tuesday: .at(8, 30)], remindMinutes: 30)
        let saved = await week.setDropoffDefaultDriver(memberId: "Alex")
        XCTAssertTrue(saved)
        XCTAssertEqual(week.dropoffDefaultDriver(), "Alex")
        XCTAssertEqual(week.shownDropoffPlan().availableDriver(on: .tuesday), "Alex")
        let onHome = week.homeDay(at: week.today).entries.first
        XCTAssertEqual(onHome?.title, "Wegbringen Kim")
        XCTAssertEqual(onHome?.person, "Alex")
    }

    func testADriverForOneDayAndTheWayBackToTheStandingDriver() async {
        let week = await model()
        _ = await week.saveDropoffTimes([.tuesday: .at(8, 30)], remindMinutes: 30)
        _ = await week.setDropoffDefaultDriver(memberId: "Alex")
        _ = await week.setDropoffDriver(day: .tuesday, memberId: "Sam")
        XCTAssertEqual(week.shownDropoffPlan().driverByDay[.tuesday], "Sam")
        _ = await week.setDropoffDriver(day: .tuesday, memberId: nil)
        XCTAssertEqual(week.shownDropoffPlan().driverByDay[.tuesday], "Alex")
    }

    func testAChangedAndACancelledDayCanBeTakenBack() async {
        let week = await model()
        _ = await week.saveDropoffTimes([.tuesday: .at(8, 30)], remindMinutes: 30)
        _ = await week.setDropoffOverride(day: .tuesday, override: .time(.at(8, 0)))
        XCTAssertEqual(week.shownDropoffPlan().pickupTime(on: .tuesday), .at(8, 0))
        _ = await week.setDropoffOverride(day: .tuesday, override: .cancelled)
        XCTAssertNil(week.shownDropoffPlan().pickupTime(on: .tuesday))
        XCTAssertTrue(
            ways(week, .tuesday).contains { $0.direction == .dropoff },
            "a cancelled day still shows its line, so it can be undone"
        )
        _ = await week.setDropoffOverride(day: .tuesday, override: nil)
        XCTAssertEqual(week.shownDropoffPlan().pickupTime(on: .tuesday), .at(8, 30))
    }

    func testTheReminderLeadTimeIsKept() async {
        let week = await model()
        _ = await week.saveDropoffTimes([.tuesday: .at(8, 30)], remindMinutes: 45)
        XCTAssertEqual(week.calendarData(for: nil).dropoff.remindMinutes, 45)
    }

    func testAFailedSaveSaysSoAndKeepsTheOldTimes() async {
        let failing = WeekViewModel(source: FailingSource())
        let saved = await failing.saveDropoffTimes([.monday: .at(8, 30)], remindMinutes: 30)
        XCTAssertFalse(saved)
        XCTAssertNotNil(failing.errorMessage)
    }

    func testTheBackupHasTheDropoffTimes() async throws {
        let source = DemoDataSource()
        try await source.setDropoffTimes([.monday: .at(8, 30)], remindMinutes: 30, child: nil)
        let data = try await FamilyBackup.make(from: source, now: Date())
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let list = try XCTUnwrap(file["dropoffs"] as? [[String: Any]])
        XCTAssertEqual(list.count, 1)
        XCTAssertEqual(list.first?["child"] as? String, "Kim")
        XCTAssertEqual(list.first?["time"] as? String, "08:30")
    }

    func testTheReminderPushIsNamedForBothRuns() {
        XCTAssertTrue(PushKind.pickup.title.contains("Wegbringen"))
        XCTAssertTrue(PushKind.pickup.detail.contains("Wegbringen"))
    }
}
