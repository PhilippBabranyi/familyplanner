import XCTest
@testable import FamilyPlanner

/// The dandelion seed news reads in the chosen language.
final class HomeNewsLanguageTests: XCTestCase {
    private var today: Date { WeekBuilder.date(fromISO: "2026-11-24", calendar: WeekBuilder.calendar())! }

    override func tearDown() {
        LanguageManager.shared.language = .de
        super.tearDown()
    }

    func testTaskNewsIsBilingual() {
        let board = TaskBoard(tasks: [TaskItem(id: "a", title: "a", assignee: "Alex", due: "", status: .open)])
        LanguageManager.shared.language = .de
        XCTAssertEqual(HomeNews.tasks(board, me: "Alex"), "1 offen")
        LanguageManager.shared.language = .en
        XCTAssertEqual(HomeNews.tasks(board, me: "Alex"), "1 open")
    }

    func testOccasionNewsIsBilingual() {
        let occ = [Occasion(id: "x", name: "Oma", kind: .birthday, month: 11, day: 25, year: nil, remindDays: 7)]
        LanguageManager.shared.language = .de
        XCTAssertEqual(HomeNews.occasions(occ, today: today), "Oma morgen")
        LanguageManager.shared.language = .en
        XCTAssertEqual(HomeNews.occasions(occ, today: today), "Oma tomorrow")
    }
}
