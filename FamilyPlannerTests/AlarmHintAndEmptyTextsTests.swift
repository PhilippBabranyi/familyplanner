import XCTest
@testable import FamilyPlanner

/// "When alarms are switched off for the app, the form tells me where to switch them on."
final class AlarmHintTests: XCTestCase {
    func testDeniedAlarmsShowAHintToTheSettings() {
        let status = AlarmStatus(permission: .denied, count: 0, next: nil)
        XCTAssertTrue(status.needsSettingsHint)
    }

    func testAllowedOrNotYetAskedAlarmsShowNoHint() {
        XCTAssertFalse(AlarmStatus(permission: .allowed, count: 2, next: nil).needsSettingsHint)
        XCTAssertFalse(AlarmStatus(permission: .notAsked, count: 0, next: nil).needsSettingsHint)
    }

    func testTheHintSaysWhatToDo() {
        XCTAssertTrue(AlarmFields.settingsHint.contains("Einstellungen"))
    }
}

/// "An empty screen says why it is empty and what to do, instead of showing nothing."
final class EmptyTextsTests: XCTestCase {
    func testAnEmptyDayInTheWeekSaysSo() {
        XCTAssertEqual(EmptyTexts.emptyDay, "Für diesen Tag ist nichts eingetragen. Mit + legst du etwas an.")
    }

    func testAnEmptyShoppingListTellsWhereToWrite() {
        XCTAssertTrue(EmptyTexts.emptyShopping.contains("leer"))
        XCTAssertTrue(EmptyTexts.emptyShopping.contains("oben"))
    }

    func testEachTaskTabHasItsOwnText() {
        let open = EmptyTexts.noTasks(in: .open)
        let doing = EmptyTexts.noTasks(in: .doing)
        let done = EmptyTexts.noTasks(in: .done)
        XCTAssertEqual(Set([open, doing, done]).count, 3)
        XCTAssertTrue(done.contains("erledigt"))
    }
}
