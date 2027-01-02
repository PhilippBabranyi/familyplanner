import XCTest
@testable import FamilyPlanner

/// "When the app is set to English, the dates, weekdays and words like 'today'/'tomorrow', the recurrence and
/// reminder labels and the occasion lines are English; in German they read exactly as before."
final class AppTextLanguageTests: XCTestCase {
    private let today = "2026-11-24" // Tuesday

    override func tearDown() {
        LanguageManager.shared.language = .de
        super.tearDown()
    }

    private func task(dueOn: String?, time: String? = nil) -> TaskItem {
        TaskItem(
            id: "t", title: "t", assignee: nil, assigneeId: nil, dueOn: dueOn, dueTime: time,
            due: DueText.make(from: dueOn), status: .open
        )
    }

    private func words(_ dueOn: String?, _ time: String? = nil) -> String {
        TaskDue(task(dueOn: dueOn, time: time), today: today).text
    }

    // MARK: - Weekdays

    func testWeekdayNamesSwitch() {
        LanguageManager.shared.language = .en
        XCTAssertEqual(Weekday.friday.longName, "Friday")
        XCTAssertEqual(Weekday.monday.shortName, "Mon")
    }

    func testWeekdayNamesStayGermanByDefault() {
        XCTAssertEqual(Weekday.friday.longName, "Freitag")
        XCTAssertEqual(Weekday.monday.shortName, "Mo")
    }

    // MARK: - Relative due words

    func testDueWordsSwitchToEnglish() {
        LanguageManager.shared.language = .en
        XCTAssertEqual(words("2026-11-24"), "today")
        XCTAssertEqual(words("2026-11-25"), "tomorrow")
        XCTAssertEqual(words("2026-11-24", "09:00"), "today until 09:00")
        XCTAssertEqual(words("2026-11-27"), "until Friday")
        XCTAssertEqual(words("2026-11-23"), "overdue since yesterday")
        XCTAssertEqual(words("2026-11-20"), "overdue since Friday")
        XCTAssertEqual(words("2026-12-01"), "by 12/1")
    }

    func testDueWordsStayGermanByDefault() {
        XCTAssertEqual(words("2026-11-24"), "heute")
        XCTAssertEqual(words("2026-11-24", "09:00"), "heute bis 09:00 Uhr")
        XCTAssertEqual(words("2026-11-23"), "überfällig seit gestern")
    }

    // MARK: - Recurrence and reminder labels

    func testRhythmAndReminderSwitch() {
        LanguageManager.shared.language = .en
        XCTAssertEqual(Rhythm.weekly.title, "Weekly")
        XCTAssertEqual(ReminderChoice.title(1440), "1 day before")
        XCTAssertEqual(ReminderChoice.title(ReminderChoice.none), "None")
    }

    // MARK: - Occasions

    func testOccasionKindAndLabelsSwitch() {
        LanguageManager.shared.language = .en
        XCTAssertEqual(OccasionKind.birthday.title, "Birthday")
        XCTAssertEqual(OccasionKind.deathday.title, "Memorial day")
        let birthday = Occasion(
            id: "o", name: "Sam", kind: .birthday, month: 1, day: 1, year: 1990, remindDays: 7
        )
        let onDate = WeekBuilder.date(fromISO: "2030-01-01", calendar: WeekBuilder.calendar()) ?? Date()
        XCTAssertEqual(birthday.label(on: onDate), "Birthday, turns 40")
    }

    func testOccasionLabelStaysGermanByDefault() {
        XCTAssertEqual(OccasionKind.birthday.title, "Geburtstag")
        let birthday = Occasion(
            id: "o", name: "Sam", kind: .birthday, month: 1, day: 1, year: 1990, remindDays: 7
        )
        let onDate = WeekBuilder.date(fromISO: "2030-01-01", calendar: WeekBuilder.calendar()) ?? Date()
        XCTAssertEqual(birthday.label(on: onDate), "Geburtstag, 40 Jahre")
    }
}
