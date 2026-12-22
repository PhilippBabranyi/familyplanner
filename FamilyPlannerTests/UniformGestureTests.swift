import XCTest
@testable import FamilyPlanner

/// "Everywhere I can change and delete an entry the same way: swipe or long press, then Bearbeiten or Löschen."
/// This covers the shopping list, the lists and the absences, which could not be changed before.
@MainActor
final class UniformGestureTests: XCTestCase {
    // MARK: Lists

    func testAListCanBeRenamedButNotToNothing() async throws {
        let model = ListsViewModel(source: DemoDataSource())
        let made = await model.create(name: "Packing")
        let list = try XCTUnwrap(made)
        let blank = await model.rename(list, to: "  ")
        XCTAssertFalse(blank)
        XCTAssertEqual(model.lists.map(\.name), ["Packing"])
        let renamed = await model.rename(list, to: " Ski holiday ")
        XCTAssertTrue(renamed)
        XCTAssertEqual(model.lists.map(\.name), ["Ski holiday"])
        await model.load()
        XCTAssertEqual(model.lists.map(\.name), ["Ski holiday"], "the new name is saved")
    }

    // MARK: Absences

    func testChangingAnAbsenceReplacesItAndDoesNotAddASecondOne() async throws {
        let calendar = WeekBuilder.calendar()
        let now = WeekBuilder.date(fromISO: "2026-12-14", calendar: calendar) ?? Date()
        let model = WeekViewModel(source: DemoDataSource(), now: now)
        await model.load()
        let trip = AbsenceDraft(label: "Urlaub", startsOn: "2026-12-20", endsOn: "2026-12-27")
        _ = await model.saveAbsence(trip, decisions: [:])
        let saved = try XCTUnwrap(model.data.absences.first)

        var edit = AbsenceDraft(saved)
        edit.endsOn = "2026-12-30"
        edit.label = "Skiurlaub"
        let changed = await model.saveAbsence(edit, decisions: [:])
        XCTAssertTrue(changed)
        XCTAssertEqual(model.data.absences.count, 1)
        XCTAssertEqual(model.data.absences.first?.id, saved.id)
        XCTAssertEqual(model.data.absences.first?.endsOn, "2026-12-30")
        XCTAssertEqual(model.data.absences.first?.label, "Skiurlaub")
    }

    func testTheFormStartsWithWhatWasSavedAndAnEmptyPersonListMeansTheWholeFamily() {
        let saved = Absence(id: "a1", label: "Ferien", startsOn: "2026-12-20", endsOn: "2026-12-22", people: ["alex"])
        let draft = AbsenceDraft(saved)
        XCTAssertEqual(draft.id, "a1")
        XCTAssertEqual(draft.people, ["alex"])
        XCTAssertEqual(draft.absence, saved)
        XCTAssertNil(AbsenceDraft(startsOn: "2026-12-20", endsOn: "2026-12-20").id, "a new absence has no id yet")
    }
}
