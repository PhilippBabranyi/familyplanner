import XCTest
@testable import FamilyPlanner

/// "We are away over Christmas: tasks with a date in that time are asked about, and I see how the trip meets the
/// school holidays."
final class AbsenceFollowUpTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()

    private func task(
        _ id: String, due: String?, for person: String?, status: TaskStatus = .open
    ) -> TaskItem {
        TaskItem(
            id: id, title: "T-\(id)", assignee: person, assigneeId: person, dueOn: due, due: due ?? "ohne Datum",
            status: status
        )
    }

    private func trip(_ first: String, _ last: String, people: Set<String> = []) -> AbsenceDraft {
        AbsenceDraft(label: "Urlaub", startsOn: first, endsOn: last, people: people)
    }

    private func holiday(_ name: String, _ first: String, _ last: String) -> Holiday {
        Holiday(id: name, name: name, startsOn: first, endsOn: last)
    }

    private var today: Date { WeekBuilder.date(fromISO: "2026-12-18", calendar: calendar) ?? Date() }

    // MARK: Tasks

    func testOnlyOpenTasksWithADateInTheTimeOfThePeopleAwayAreAskedAbout() {
        let tasks = [
            task("in", due: "2026-12-24", for: "alex"), task("sam", due: "2026-12-24", for: "sam"),
            task("before", due: "2026-12-19", for: "alex"), task("after", due: "2026-12-30", for: "alex"),
            task("undated", due: nil, for: "alex"), task("done", due: "2026-12-24", for: "alex", status: .done),
            task("nobody", due: "2026-12-24", for: nil), task("doing", due: "2026-12-26", for: "ALEX", status: .doing)
        ]
        let found = AbsencePlanner.affectedTasks(by: trip("2026-12-20", "2026-12-29", people: ["alex"]), in: tasks)
        XCTAssertEqual(found.map(\.id), ["in", "doing"])
    }

    func testWhenTheWholeFamilyIsAwayTasksOfEverybodyAndOfNobodyAreAskedAbout() {
        let tasks = [task("a", due: "2026-12-24", for: "alex"), task("n", due: "2026-12-25", for: nil)]
        let found = AbsencePlanner.affectedTasks(by: trip("2026-12-20", "2026-12-29"), in: tasks)
        XCTAssertEqual(found.map(\.id), ["a", "n"])
    }

    func testTheFirstAndTheLastDayOfTheTripCount() {
        let tasks = [task("first", due: "2026-12-20", for: nil), task("last", due: "2026-12-29", for: nil)]
        XCTAssertEqual(AbsencePlanner.affectedTasks(by: trip("2026-12-20", "2026-12-29"), in: tasks).count, 2)
    }

    func testAnInvalidTripAsksAboutNothing() {
        let tasks = [task("a", due: "2026-12-24", for: nil)]
        XCTAssertTrue(AbsencePlanner.affectedTasks(by: trip("2026-12-29", "2026-12-20"), in: tasks).isEmpty)
    }

    func testTheReturnDayIsTheDayAfterAlsoOverTheEndOfTheYear() {
        XCTAssertEqual(AbsencePlanner.returnDay(of: trip("2026-12-20", "2026-12-29"), calendar: calendar), "2026-12-30")
        let newYear = AbsencePlanner.returnDay(of: trip("2026-12-20", "2026-12-31"), calendar: calendar)
        XCTAssertEqual(newYear, "2027-01-01")
        XCTAssertEqual(AbsencePlanner.returnDay(of: trip("2027-02-20", "2027-02-28"), calendar: calendar), "2027-03-01")
    }

    // MARK: School holidays

    func testWithoutEnteredHolidaysThereIsNoHint() {
        let hint = AbsencePlanner.holidayHint(for: trip("2026-12-21", "2026-12-23"), holidays: [], calendar: calendar)
        XCTAssertNil(hint)
    }

    func testATripInsideTheHolidaysSaysSo() {
        let hint = AbsencePlanner.holidayHint(
            for: trip("2026-12-23", "2026-12-30"), holidays: [holiday("Weihnachtsferien", "2026-12-21", "2027-01-05")],
            calendar: calendar
        )
        XCTAssertEqual(hint, "Liegt in den Ferien (Weihnachtsferien).")
    }

    func testSchoolDaysOutsideTheHolidaysAreCounted() {
        let holidays = [holiday("Weihnachtsferien", "2026-12-23", "2027-01-05")]
        // Mon 21 and Tue 22 December are school days, 23 to 25 are holidays.
        let partly = AbsencePlanner.holidayHint(
            for: trip("2026-12-21", "2026-12-25"), holidays: holidays, calendar: calendar
        )
        XCTAssertEqual(
            partly, "2 Schultage fallen in die Schulzeit, der Rest liegt in den Ferien (Weihnachtsferien)."
        )
        let outside = AbsencePlanner.holidayHint(
            for: trip("2026-12-14", "2026-12-18"), holidays: holidays, calendar: calendar
        )
        XCTAssertEqual(outside, "5 Schultage fallen in die Schulzeit, das Kind fehlt dann in der Schule.")
    }

    func testASingleSchoolDayIsNamedInTheSingular() {
        let hint = AbsencePlanner.holidayHint(
            for: trip("2026-12-18", "2026-12-20"), holidays: [holiday("Ferien", "2026-12-23", "2027-01-05")],
            calendar: calendar
        )
        XCTAssertEqual(hint, "1 Schultag fällt in die Schulzeit, das Kind fehlt dann in der Schule.")
    }

    func testAWeekendOnlyTripHasNoHint() {
        // 2026-12-19 is a Saturday.
        XCTAssertNil(AbsencePlanner.holidayHint(
            for: trip("2026-12-19", "2026-12-20"), holidays: [holiday("Ferien", "2026-12-23", "2027-01-05")],
            calendar: calendar
        ))
    }

    // MARK: Saving

    @MainActor
    func testSavingMovesTheChosenTasksToTheReturnDayAndLeavesTheOthers() async throws {
        let source = DemoDataSource()
        for (title, day) in [("Geschenk", "2026-12-24"), ("Auto waschen", "2026-12-26"), ("Danach", "2027-01-10")] {
            try await source.saveTask(TaskDraft(id: nil, title: title, assigneeId: nil, dueOn: day, dueTime: "09:30"))
        }
        let before = try await source.loadTasks().tasks.filter { $0.dueOn != nil }
        let gift = try XCTUnwrap(before.first { $0.title == "Geschenk" })
        let car = try XCTUnwrap(before.first { $0.title == "Auto waschen" })
        let model = WeekViewModel(source: source, now: today)
        await model.load()

        let saved = await model.saveAbsence(
            trip("2026-12-20", "2026-12-29"), decisions: [:],
            taskDecisions: [gift.id: .moveToReturn, car.id: .keep]
        )

        XCTAssertTrue(saved)
        let after = try await source.loadTasks().tasks
        XCTAssertEqual(after.first { $0.id == gift.id }?.dueOn, "2026-12-30", "moved to the day after the return")
        XCTAssertEqual(after.first { $0.id == gift.id }?.dueTime, "09:30", "the time of day stays")
        XCTAssertEqual(after.first { $0.id == gift.id }?.title, "Geschenk")
        XCTAssertEqual(after.first { $0.id == car.id }?.dueOn, "2026-12-26", "a kept task is not touched")
        XCTAssertEqual(after.first { $0.title == "Danach" }?.dueOn, "2027-01-10")
        let count = try await source.loadTasks().tasks.count
        XCTAssertEqual(count, DemoData.taskBoard.tasks.count + 3, "moving does not create copies")
    }

    @MainActor
    func testWithoutADecisionNoTaskIsTouched() async throws {
        let source = DemoDataSource()
        try await source.saveTask(TaskDraft(id: nil, title: "Geschenk", assigneeId: nil, dueOn: "2026-12-24"))
        let model = WeekViewModel(source: source, now: today)
        await model.load()
        let asked = await model.affectedTasks(by: trip("2026-12-20", "2026-12-29"))
        XCTAssertEqual(asked.map(\.title), ["Geschenk"])
        _ = await model.saveAbsence(trip("2026-12-20", "2026-12-29"), decisions: [:])
        let tasks = try await source.loadTasks().tasks
        XCTAssertEqual(tasks.first { $0.title == "Geschenk" }?.dueOn, "2026-12-24")
    }

    func testTheHintForMissedSchoolDaysIsEnglishInEnglish() {
        LanguageManager.shared.language = .en
        defer { LanguageManager.shared.language = .de }
        let holidays = [holiday("Weihnachtsferien", "2026-12-23", "2027-01-05")]
        let outside = AbsencePlanner.holidayHint(
            for: trip("2026-12-14", "2026-12-18"), holidays: holidays, calendar: calendar
        )
        XCTAssertEqual(outside, "5 school days fall in term time, so the child would miss school.")
    }
}
