import XCTest
@testable import FamilyPlanner

/// "The week is one list from Monday to Sunday. Bringing and picking up are lines like any other, by time."
/// (Design check, package 4.) The demo week is 23 to 29 November 2026, today is Tuesday.
@MainActor
final class WeekEntriesTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    private var today: Date { WeekBuilder.date(fromISO: "2026-11-24", calendar: calendar)! }

    private func loaded(_ source: DemoDataSource = DemoDataSource()) async -> WeekViewModel {
        let model = WeekViewModel(source: source, now: today)
        await model.load()
        return model
    }

    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: today)!
    }

    private func entries(_ model: WeekViewModel, _ day: Weekday, at now: Date? = nil) -> [DayEntry] {
        model.entries(ofWeek: model.shownWeekStart, at: now ?? today)[day] ?? []
    }

    private func pickup(_ model: WeekViewModel, _ day: Weekday, at now: Date? = nil) -> DayEntry? {
        entries(model, day, at: now).first { $0.title == "Abholung Kim" }
    }

    // MARK: One list

    func testThePickupStandsBetweenTheAppointmentsWhereItsTimeIs() async {
        let model = await loaded()
        XCTAssertEqual(
            entries(model, .tuesday).map(\.title),
            ["Zahnarzt anrufen", "Zutaten fürs Kuchenbacken", "Abholung Kim", "Haushaltshilfe kommt"]
        )
        _ = await model.saveDropoffTimes([.tuesday: .at(8, 30)], remindMinutes: 30)
        XCTAssertEqual(entries(model, .tuesday).first?.title, "Wegbringen Kim")
    }

    func testWhatIsOverIsMarkedAndTheRestIsNot() async {
        let model = await loaded()
        XCTAssertTrue(entries(model, .monday).allSatisfy(\.isOver), "yesterday")
        XCTAssertEqual(entries(model, .tuesday, at: at(15, 30)).map(\.isOver), [true, true, true, false])
        XCTAssertFalse(entries(model, .wednesday).contains(where: \.isOver))
    }

    func testADoneTaskStaysInTheWeekWithItsTick() async throws {
        let source = DemoDataSource()
        try await source.saveTask(TaskDraft(title: "Karte schreiben", assigneeId: "Alex", dueOn: "2026-11-24"))
        let model = await loaded(source)
        let tasks = TasksViewModel(source: source)
        tasks.afterChange = { [weak model] in await model?.load() }
        await tasks.load()
        let task = try XCTUnwrap(entries(model, .tuesday).last)
        guard case let .task(id) = task.kind else { return XCTFail("a task without a time comes last") }
        XCTAssertFalse(task.isDone)
        _ = await tasks.markDone(id: id)
        XCTAssertEqual(entries(model, .tuesday).last?.isDone, true)
        _ = await tasks.reopen(id: id)
        XCTAssertEqual(entries(model, .tuesday).last?.isDone, false, "a second tap takes the tick away")
    }

    // MARK: Who takes the way?

    func testAWayIsOpenUntilSomebodyIsEnteredOrItIsOver() async throws {
        let model = await loaded()
        XCTAssertEqual(pickup(model, .tuesday)?.isOpen, true)
        XCTAssertEqual(pickup(model, .monday)?.isOpen, false, "nobody has to be found for yesterday")
        XCTAssertEqual(pickup(model, .tuesday, at: at(16))?.isOpen, false)
        guard case let .way(way)? = pickup(model, .tuesday)?.kind else { return XCTFail("the pickup is a way") }
        _ = await model.answer(way, with: Member(id: "Sam", name: "Sam"))
        XCTAssertEqual(pickup(model, .tuesday)?.isOpen, false)
        XCTAssertEqual(pickup(model, .tuesday)?.person, "Sam")
        XCTAssertEqual(pickup(model, .wednesday)?.isOpen, true, "only this day")
    }

    func testAPersonWhoIsAwayIsNamedAndTheWayIsOpenAgain() async throws {
        let model = await loaded()
        _ = await model.setPickupDriver(day: .wednesday, memberId: "Alex")
        try await model.source.saveAbsence(
            AbsenceDraft(label: "Reise", startsOn: "2026-11-25", endsOn: "2026-11-25", people: ["Alex"])
        )
        await model.load()
        XCTAssertEqual(pickup(model, .wednesday)?.isOpen, true)
        XCTAssertEqual(pickup(model, .wednesday)?.detail, "Alex ist abwesend")
    }

    // MARK: Fällt aus

    func testACancelledPickupStaysAsALineAndCanBeTakenBack() async throws {
        let model = await loaded()
        guard case let .way(way)? = pickup(model, .wednesday)?.kind else { return XCTFail("the pickup is a way") }
        _ = await model.setCancelled(way, cancelled: true)
        let line = try XCTUnwrap(pickup(model, .wednesday))
        XCTAssertTrue(line.isCancelled)
        XCTAssertFalse(line.isOpen, "nobody is asked for a pickup that does not take place")
        XCTAssertEqual(line.detail, "Fällt aus")
        XCTAssertEqual(line.time, .at(15, 20), "it stays at its place")
        XCTAssertEqual(pickup(model, .thursday)?.isCancelled, false, "only this day")
        _ = await model.setCancelled(way, cancelled: false)
        XCTAssertEqual(pickup(model, .wednesday)?.isCancelled, false)
        XCTAssertEqual(pickup(model, .wednesday)?.time, .at(15, 20))
    }

    func testACancelledAppointmentSaysSo() async throws {
        let model = await loaded()
        let dentist = try XCTUnwrap(model.shownPlan.items(on: .tuesday).first { $0.title == "Zahnarzt anrufen" })
        _ = await model.setCancelled(dentist, cancelled: true)
        let line = try XCTUnwrap(entries(model, .tuesday).first)
        XCTAssertTrue(line.isCancelled)
        XCTAssertEqual(line.detail, "Fällt aus")
    }

    // MARK: The form of one day

    func testTheFormSavesPersonTimeAndNoteForThisDayOnly() async throws {
        let model = await loaded()
        guard case let .way(way)? = pickup(model, .wednesday)?.kind else { return XCTFail("the pickup is a way") }
        var form = model.form(for: way)
        XCTAssertEqual(form, WayForm(driver: nil, time: .at(15, 20)), "as usual, nobody entered")
        form.driver = "Alex"
        form.time = .at(14, 0)
        form.extra = " Buch zurückbringen "
        let saved = await model.save(form, for: way)
        XCTAssertTrue(saved)
        let line = try XCTUnwrap(pickup(model, .wednesday))
        XCTAssertEqual(line.person, "Alex")
        XCTAssertEqual(line.time, .at(14, 0))
        XCTAssertEqual(line.detail, "statt 15:20 Uhr · Buch zurückbringen")
        XCTAssertEqual(pickup(model, .friday)?.time, .at(15, 20))

        form = model.form(for: way)
        form.driver = nil
        form.time = .at(15, 20)
        form.extra = ""
        _ = await model.save(form, for: way)
        XCTAssertEqual(pickup(model, .wednesday)?.isOpen, true, "Niemand")
        XCTAssertNil(pickup(model, .wednesday)?.detail, "everything is as usual again")
    }

    func testTheFormOfTheWayToSchoolFallsBackToTheStandingDriver() async throws {
        let model = await loaded()
        _ = await model.saveDropoffTimes([.wednesday: .at(8, 30)], remindMinutes: 30)
        _ = await model.setDropoffDefaultDriver(memberId: "Alex")
        guard case let .way(way)? = entries(model, .wednesday).first(where: { $0.title == "Wegbringen Kim" })?.kind
        else { return XCTFail("there is a way to school") }
        var form = model.form(for: way)
        XCTAssertNil(form.driver, "nobody is entered for the day itself")
        form.driver = "Sam"
        form.time = .at(8, 0)
        _ = await model.save(form, for: way)
        XCTAssertEqual(model.dropoffDriverName(on: .wednesday), "Sam")
        XCTAssertEqual(model.shownDropoffPlan().pickupTime(on: .wednesday), .at(8, 0))
        form.driver = nil
        _ = await model.save(form, for: way)
        XCTAssertEqual(model.dropoffDriverName(on: .wednesday), "Alex", "as usual")
    }

    func testAFailedSaveKeepsTheFormAndSaysSo() async {
        let form = WayForm(driver: "Alex", time: .at(8, 0))
        let model = WeekViewModel(source: FailingSource(), now: today)
        let saved = await model.save(form, for: DayWay(direction: .dropoff, day: "2026-11-25"))
        XCTAssertFalse(saved)
        XCTAssertNotNil(model.errorMessage)
    }

    func testNothingToTakeAlongIsDifferentFromTheUsual() {
        var form = WayForm(time: .at(15, 20))
        XCTAssertNil(form.note, "as usual")
        form.bringsNothing = true
        XCTAssertEqual(form.note, "")
        XCTAssertNil(form.override(usual: .at(15, 20)))
        XCTAssertEqual(form.override(usual: .at(15, 0)), .time(.at(15, 20)))
        form.isCancelled = true
        XCTAssertEqual(form.override(usual: .at(15, 20)), .cancelled)
    }
}
