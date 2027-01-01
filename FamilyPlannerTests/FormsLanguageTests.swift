import XCTest
@testable import FamilyPlanner

/// The "+" menu choices and the alarm lead-time labels read in the chosen language.
final class FormsLanguageTests: XCTestCase {
    override func tearDown() {
        LanguageManager.shared.language = .de
        super.tearDown()
    }

    func testNewChoiceTitlesAreBilingual() {
        LanguageManager.shared.language = .de
        XCTAssertEqual(NewChoice.appointment.title, "Termin")
        XCTAssertEqual(NewChoice.task.title, "Aufgabe")
        LanguageManager.shared.language = .en
        XCTAssertEqual(NewChoice.appointment.title, "Appointment")
        XCTAssertEqual(NewChoice.task.title, "Task")
    }

    func testAlarmLabelIsBilingual() {
        LanguageManager.shared.language = .de
        XCTAssertEqual(AlarmFields.label(minutes: 0), "Zur Uhrzeit")
        XCTAssertEqual(AlarmFields.label(minutes: 5), "5 Minuten vorher")
        LanguageManager.shared.language = .en
        XCTAssertEqual(AlarmFields.label(minutes: 0), "At the time")
        XCTAssertEqual(AlarmFields.label(minutes: 5), "5 minutes before")
    }
}
