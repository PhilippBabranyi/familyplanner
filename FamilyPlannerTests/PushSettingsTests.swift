import XCTest
@testable import FamilyPlanner

/// "I decide for myself which pushes I get: the morning list yes, the monthly recap no."
@MainActor
final class PushSettingsTests: XCTestCase {
    func testEverythingIsOnUntilSomethingIsSwitchedOff() {
        let preferences = PushPreferences()
        for kind in PushKind.allCases { XCTAssertTrue(preferences.isOn(kind), "\(kind)") }
    }

    func testSwitchingOneKindOffLeavesTheOthersOn() {
        let preferences = PushPreferences().setting(.morning, to: false)
        XCTAssertFalse(preferences.isOn(.morning))
        for kind in PushKind.allCases where kind != .morning { XCTAssertTrue(preferences.isOn(kind), "\(kind)") }
    }

    func testSwitchingBackOnWorks() {
        let preferences = PushPreferences().setting(.pickup, to: false).setting(.pickup, to: true)
        XCTAssertEqual(preferences, PushPreferences())
    }

    func testTheNamesAreTheOnesTheServerKnows() {
        XCTAssertEqual(
            PushKind.allCases.map(\.rawValue),
            ["morning", "evening", "entries", "pickup", "events", "tasks", "occasions", "recap"]
        )
    }

    func testEveryKindHasATextToShow() {
        for kind in PushKind.allCases {
            XCTAssertFalse(kind.title.isEmpty)
            XCTAssertFalse(kind.detail.isEmpty)
        }
    }

    func testTheRowOfTheDatabaseTurnsIntoThePreferences() throws {
        let json = #"{"morning":false,"evening":true,"entries":true,"pickup":false,"recap":true}"#
        let row = try JSONDecoder().decode(PushPreferencesRow.self, from: Data(json.utf8))
        XCTAssertEqual(row.makePreferences(), PushPreferences(off: [.morning, .pickup]))
    }

    func testTheAppointmentReminderCanBeSwitchedOffOnItsOwn() {
        let preferences = PushPreferences().setting(.events, to: false)
        XCTAssertFalse(preferences.isOn(.events))
        for kind in PushKind.allCases where kind != .events { XCTAssertTrue(preferences.isOn(kind), "\(kind)") }
    }

    func testTheRowWithTheAppointmentReminderOffTurnsIntoThePreferences() throws {
        let json = #"{"morning":true,"evening":true,"entries":true,"pickup":true,"recap":true,"events":false}"#
        let row = try JSONDecoder().decode(PushPreferencesRow.self, from: Data(json.utf8))
        XCTAssertEqual(row.makePreferences(), PushPreferences(off: [.events]))
    }

    func testARowWithoutTheAppointmentReminderColumnCountsAsOn() throws {
        let json = #"{"morning":true,"evening":true,"entries":true,"pickup":true,"recap":true}"#
        let row = try JSONDecoder().decode(PushPreferencesRow.self, from: Data(json.utf8))
        XCTAssertTrue(row.makePreferences().isOn(.events))
    }

    func testTheOccasionReminderCanBeSwitchedOffOnItsOwn() {
        let preferences = PushPreferences().setting(.occasions, to: false)
        XCTAssertFalse(preferences.isOn(.occasions))
        for kind in PushKind.allCases where kind != .occasions { XCTAssertTrue(preferences.isOn(kind), "\(kind)") }
    }

    func testTheRowWithTheOccasionReminderOffTurnsIntoThePreferences() throws {
        let json = #"{"morning":true,"evening":true,"entries":true,"pickup":true,"recap":true,"#
            + #""events":true,"tasks":true,"occasions":false}"#
        let row = try JSONDecoder().decode(PushPreferencesRow.self, from: Data(json.utf8))
        XCTAssertEqual(row.makePreferences(), PushPreferences(off: [.occasions]))
    }

    func testARowWithoutTheOccasionColumnCountsAsOn() throws {
        let json = #"{"morning":true,"evening":true,"entries":true,"pickup":true,"recap":true}"#
        let row = try JSONDecoder().decode(PushPreferencesRow.self, from: Data(json.utf8))
        XCTAssertTrue(row.makePreferences().isOn(.occasions))
    }

    func testTheTaskReminderCanBeSwitchedOffOnItsOwn() {
        let preferences = PushPreferences().setting(.tasks, to: false)
        XCTAssertFalse(preferences.isOn(.tasks))
        for kind in PushKind.allCases where kind != .tasks { XCTAssertTrue(preferences.isOn(kind), "\(kind)") }
    }

    func testTheRowWithTheTaskReminderOffTurnsIntoThePreferences() throws {
        let json = #"{"morning":true,"evening":true,"entries":true,"pickup":true,"recap":true,"#
            + #""events":true,"tasks":false}"#
        let row = try JSONDecoder().decode(PushPreferencesRow.self, from: Data(json.utf8))
        XCTAssertEqual(row.makePreferences(), PushPreferences(off: [.tasks]))
    }

    func testARowWithoutTheTaskReminderColumnCountsAsOn() throws {
        let json = #"{"morning":true,"evening":true,"entries":true,"pickup":true,"recap":true}"#
        let row = try JSONDecoder().decode(PushPreferencesRow.self, from: Data(json.utf8))
        XCTAssertTrue(row.makePreferences().isOn(.tasks))
    }

    func testASwitchIsRememberedByTheSource() async throws {
        let source = DemoDataSource()
        let model = PushSettingsModel(source: source)
        await model.set(.evening, enabled: false)
        XCTAssertFalse(model.preferences.isOn(.evening))
        let again = PushSettingsModel(source: source)
        await again.load()
        XCTAssertFalse(again.preferences.isOn(.evening))
        XCTAssertTrue(again.preferences.isOn(.morning))
    }

    func testLoadingShowsWhatWasSwitchedOff() async throws {
        let source = DemoDataSource()
        try await source.setPushPreference(kind: .recap, enabled: false)
        let model = PushSettingsModel(source: source)
        await model.load()
        XCTAssertFalse(model.preferences.isOn(.recap))
        XCTAssertTrue(model.isLoaded)
    }

    func testAFailedSaveGoesBackAndSaysSo() async {
        let source = DemoDataSource()
        await source.makePushSavingFail()
        let model = PushSettingsModel(source: source)
        await model.load()
        await model.set(.morning, enabled: false)
        XCTAssertTrue(model.preferences.isOn(.morning), "the switch jumps back")
        XCTAssertNotNil(model.errorMessage)
    }

    func testASwitchThatWasNotSavedIsNotRememberedByTheSource() async throws {
        let source = DemoDataSource()
        await source.makePushSavingFail()
        await PushSettingsModel(source: source).set(.morning, enabled: false)
        let stored = try await source.loadPushPreferences()
        XCTAssertTrue(stored.isOn(.morning))
    }

    func testWhenLoadingFailsEverythingStaysOnAndThereIsAMessage() async throws {
        let model = PushSettingsModel(source: FailingSource())
        await model.load()
        XCTAssertFalse(model.isLoaded)
        XCTAssertNotNil(model.errorMessage)
        XCTAssertEqual(model.preferences, PushPreferences())
    }

    func testTheNotificationsScreenLivesUnderMore() {
        XCTAssertEqual(Route.notifications.tab, .more)
        XCTAssertFalse(Route.tabs.contains(.notifications))
    }
}
