import XCTest
@testable import FamilyPlanner

/// "Familienrat": what waits for a decision, on one page. Nothing is compared between people.
final class FamilyCouncilTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    private let today = "2026-12-28"
    private var now: Date { WeekBuilder.date(fromISO: today, calendar: calendar)! }

    private func task(
        _ id: String, assignee: String? = nil, dueOn: String? = nil, status: TaskStatus = .open
    ) -> TaskItem {
        TaskItem(
            id: id, title: "Aufgabe \(id)", assignee: assignee, dueOn: dueOn, due: dueOn ?? "ohne Datum", status: status
        )
    }

    private func council(
        suggestions: Int = 0, tasks: [TaskItem] = [], ways: [String] = [], occasions: [Occasion] = []
    ) -> FamilyCouncil {
        FamilyCouncil.make(
            .init(suggestions: suggestions, openWays: ways, occasions: occasions),
            board: TaskBoard(tasks: tasks), today: today, now: now
        )
    }

    private func occasion(_ name: String, month: Int, day: Int) -> Occasion {
        Occasion(id: name, name: name, kind: .birthday, month: month, day: day, year: nil, remindDays: 7)
    }

    func testNothingWaitingMeansAnEmptyCouncil() {
        XCTAssertTrue(council().isEmpty)
        XCTAssertNil(council().decisionsText)
    }

    func testOverdueTasksAreListedWithWhenAndWho() {
        let late = council(tasks: [task("a", assignee: "Sam", dueOn: "2026-12-27")]).late
        XCTAssertEqual(late.map(\.title), ["Aufgabe a"])
        XCTAssertEqual(late.first?.since, "überfällig seit gestern")
        XCTAssertEqual(late.first?.person, "Sam")
    }

    func testDoneTasksAndTasksNotDueYetAreNotLate() {
        let all = [
            task("done", dueOn: "2026-12-20", status: .done), task("today", dueOn: today),
            task("later", dueOn: "2026-12-30"), task("nodate")
        ]
        XCTAssertTrue(council(tasks: all).late.isEmpty)
    }

    func testTasksThatAreBeingWorkedOnCountAsLateToo() {
        XCTAssertEqual(council(tasks: [task("a", assignee: "Sam", dueOn: "2026-12-20", status: .doing)]).late.count, 1)
    }

    func testTheOldestLateTaskComesFirst() {
        let all = [task("new", dueOn: "2026-12-27"), task("old", dueOn: "2026-12-01")]
        XCTAssertEqual(council(tasks: all).late.map(\.id), ["old", "new"])
    }

    func testOnlyFiveLateTasksAreNamedAndTheRestIsCounted() {
        let all = (1...8).map { task("t\($0)", dueOn: "2026-12-0\($0)") }
        let result = council(tasks: all)
        XCTAssertEqual(result.late.count, 8)
        XCTAssertEqual(result.moreLate, 3)
        XCTAssertEqual(council(tasks: Array(all.prefix(5))).moreLate, 0)
    }

    func testOnlyOpenTasksWithoutAPersonNeedAnOwner() {
        let all = [task("a"), task("b", assignee: "Sam"), task("c", status: .doing), task("d", status: .done)]
        XCTAssertEqual(council(tasks: all).unassigned, 1)
    }

    func testTheDecisionsLineNamesWhatWaits() {
        XCTAssertEqual(council(suggestions: 2, tasks: [task("a"), task("b")]).decisionsText,
                       "2 Vorschläge in der Glocke, 2 Aufgaben ohne Zuständigen")
        XCTAssertEqual(council(suggestions: 1).decisionsText, "1 Vorschlag in der Glocke")
        XCTAssertEqual(council(tasks: [task("a")]).decisionsText, "1 Aufgabe ohne Zuständigen")
    }

    func testOpenWaysMakeTheCouncilNonEmpty() {
        let result = council(ways: ["Mo 4.1.: Abholung Kim 15:20"])
        XCTAssertFalse(result.isEmpty)
        XCTAssertEqual(result.openWays, ["Mo 4.1.: Abholung Kim 15:20"])
    }

    func testOccasionsOfTheComingWeekAreShownButDoNotMakeItBusy() {
        let result = council(occasions: [
            occasion("Anna Test", month: 12, day: 30), occasion("Fern Test", month: 3, day: 9),
            occasion("Spät Test", month: 1, day: 5)
        ])
        XCTAssertEqual(result.occasions.count, 1)
        XCTAssertTrue(result.occasions[0].hasPrefix("Anna Test: "))
        XCTAssertTrue(result.isEmpty, "a birthday is nothing to decide")
    }

    @MainActor
    func testTheDateOfAWayIsShortened() {
        XCTAssertEqual(WeekViewModel.shortDate("2026-01-04"), "4.1.")
        XCTAssertEqual(WeekViewModel.shortDate("2026-12-28"), "28.12.")
        XCTAssertEqual(WeekViewModel.shortDate("kaputt"), "kaputt")
    }

    func testTheCouncilLivesUnderMore() {
        XCTAssertEqual(Route.council.tab, .more)
        XCTAssertFalse(Route.tabs.contains(.council))
        XCTAssertEqual(Route.council.title, "Familienrat")
    }

    @MainActor
    func testTheDemoWeekGivesWayLinesInTheShortForm() async {
        let model = WeekViewModel(source: DemoDataSource())
        await model.load()
        for line in model.openWayLines(at: model.currentTime) {
            let form = #"^(Mo|Di|Mi|Do|Fr|Sa|So) \d{1,2}\.\d{1,2}\.: "#
            XCTAssertNotNil(line.range(of: form, options: .regularExpression), line)
        }
    }
}
