import XCTest
@testable import FamilyPlanner

/// Step 2 of the occasions: in the week, a gift task, the reminder time per person, the import from the contacts and
/// the backup. All names are invented. 2026-12-01 is a Tuesday.
@MainActor
final class OccasionStep2Tests: XCTestCase {
    private let calendar = WeekBuilder.calendar()

    private func day(_ iso: String) -> Date { WeekBuilder.date(fromISO: iso, calendar: calendar)! }

    private func occasion(
        _ name: String = "Anna Test", kind: OccasionKind = .birthday, month: Int = 12, day: Int = 8, year: Int? = 1980
    ) -> Occasion {
        Occasion(id: name, name: name, kind: kind, month: month, day: day, year: year, remindDays: 7)
    }

    // MARK: Week

    func testAnOccasionShowsOnItsDayInTheWeekAndOnNoOtherDay() {
        let list = [occasion()]
        XCTAssertEqual(OccasionPlan.on(day("2026-12-08"), list).map(\.name), ["Anna Test"])
        XCTAssertEqual(OccasionPlan.on(day("2026-12-07"), list), [])
        XCTAssertEqual(OccasionPlan.on(day("2027-12-08"), list).count, 1, "it comes back every year")
    }

    func testTheTimeOfDayDoesNotHideTheOccasion() {
        let evening = calendar.date(bySettingHour: 22, minute: 30, second: 0, of: day("2026-12-08"))!
        XCTAssertTrue(occasion().happens(on: evening))
    }

    func testTheLeapDayShowsOnThe28thInOtherYears() {
        let leap = occasion(month: 2, day: 29)
        XCTAssertTrue(leap.happens(on: day("2027-02-28")))
        XCTAssertFalse(leap.happens(on: day("2027-03-01")))
        XCTAssertTrue(leap.happens(on: day("2028-02-29")))
        XCTAssertFalse(leap.happens(on: day("2028-02-28")))
    }

    func testSeveralOccasionsOnOneDayAreSortedByName() {
        let list = [occasion("Zoe Test"), occasion("Amy Test")]
        XCTAssertEqual(OccasionPlan.on(day("2026-12-08"), list).map(\.name), ["Amy Test", "Zoe Test"])
    }

    func testTheWeekLabelHasNoTodayOrCountdown() {
        XCTAssertEqual(occasion().label(on: day("2026-12-08")), "Geburtstag, 46 Jahre")
        XCTAssertEqual(occasion(year: nil).label(on: day("2026-12-08")), "Geburtstag")
        XCTAssertEqual(occasion("Oma Test", kind: .deathday).label(on: day("2026-12-08")), "Todestag")
        let wedding = occasion("Hochzeit", kind: .anniversary, year: 2016)
        XCTAssertEqual(wedding.label(on: day("2026-12-08")), "Jahrestag, 10 Jahre")
    }

    // MARK: Gift task

    func testTheGiftTaskIsOffUnlessAskedFor() {
        XCTAssertFalse(OccasionDraft(name: "Anna Test").wantsGiftTask)
        XCTAssertTrue(OccasionDraft(name: "Anna Test", giftTask: true).wantsGiftTask)
    }

    func testADayOfRemembranceNeverGetsAGiftTask() {
        XCTAssertFalse(OccasionDraft(name: "Oma Test", kind: .deathday, giftTask: true).wantsGiftTask)
    }

    func testTheGiftWishIsSavedAndComesBack() async {
        let model = OccasionsModel(source: DemoDataSource())
        await model.load()
        let saved = await model.save(OccasionDraft(name: "Ben Test", month: 12, day: 2, giftTask: true))
        XCTAssertTrue(saved)
        XCTAssertEqual(model.occasions.first { $0.name == "Ben Test" }?.giftTask, true)
    }

    func testChangingTheKindToRemembranceDropsTheGiftWish() async {
        let model = OccasionsModel(source: DemoDataSource())
        await model.load()
        _ = await model.save(OccasionDraft(name: "Ben Test", kind: .deathday, month: 12, day: 2, giftTask: true))
        XCTAssertEqual(model.occasions.first { $0.name == "Ben Test" }?.giftTask, false)
    }

    func testTheRowWithoutTheGiftColumnMeansNoGiftTask() throws {
        let json = #"{"id":"00000000-0000-0000-0000-00000000d001","name":"X","kind":"birthday","month":1,"day":1,"#
            + #""birth_year":null,"remind_days":7}"#
        let row = try JSONDecoder().decode(OccasionRow.self, from: Data(json.utf8))
        XCTAssertFalse(row.makeOccasion().giftTask)
    }

    func testTheRowWithTheGiftColumnKeepsIt() throws {
        let json = #"{"id":"00000000-0000-0000-0000-00000000d001","name":"X","kind":"birthday","month":1,"day":1,"#
            + #""birth_year":null,"remind_days":7,"gift_task":true}"#
        let row = try JSONDecoder().decode(OccasionRow.self, from: Data(json.utf8))
        XCTAssertTrue(row.makeOccasion().giftTask)
    }

    func testTheGiftWishIsSentToTheDatabase() throws {
        let write = OccasionWrite(
            familyId: UUID(), name: "Anna Test", kind: "birthday", month: 1, day: 1, birthYear: nil, remindDays: 7,
            giftTask: true
        )
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(write)) as? [String: Any]
        XCTAssertEqual(object?["gift_task"] as? Bool, true)
    }

    // MARK: Reminder time per person

    func testThePersonalReminderTimeIsSavedAndCanBeTakenBack() async {
        let model = PushSettingsModel(source: DemoDataSource())
        await model.load()
        XCTAssertNil(model.occasionDays)
        await model.setOccasionDays(14)
        XCTAssertEqual(model.occasionDays, 14)
        await model.setOccasionDays(nil)
        XCTAssertNil(model.occasionDays)
    }

    func testThePersonalReminderTimeComesBackAfterLoading() async {
        let source = DemoDataSource()
        try? await source.setOccasionDays(3)
        let model = PushSettingsModel(source: source)
        await model.load()
        XCTAssertEqual(model.occasionDays, 3)
    }

    func testAFailedSaveGoesBackAndSaysWhatToDo() async {
        let model = PushSettingsModel(source: FailingSource())
        await model.setOccasionDays(7)
        XCTAssertNil(model.occasionDays)
        XCTAssertNotNil(model.errorMessage)
    }

    // MARK: Contacts

    private func contact(_ name: String, _ month: Int, _ day: Int, _ year: Int? = nil) -> ContactBirthday {
        ContactBirthday(name: name, month: month, day: day, year: year)
    }

    func testContactsAlreadyInTheListAreNotOfferedAgain() {
        let existing = [occasion("Anna Test", month: 5, day: 17)]
        let found = ContactImport.candidates(
            from: [contact("anna test", 5, 17), contact("Clara Beispiel", 3, 9)], existing: existing
        )
        XCTAssertEqual(found.map(\.name), ["Clara Beispiel"])
    }

    func testTheSameNameWithAnotherDayIsAnotherPerson() {
        let existing = [occasion("Anna Test", month: 5, day: 17)]
        XCTAssertEqual(ContactImport.candidates(from: [contact("Anna Test", 6, 1)], existing: existing).count, 1)
    }

    func testTheSameContactTwiceIsOfferedOnce() {
        let twice = [contact("Clara Beispiel", 3, 9), contact("Clara Beispiel", 3, 9)]
        let found = ContactImport.candidates(from: twice, existing: [])
        XCTAssertEqual(found.count, 1)
    }

    func testAContactsYearBefore1800MeansNoYear() {
        let all = [contact("Dora Muster", 8, 30, 1604), contact("Eva Muster", 8, 31, 1975)]
        let found = ContactImport.candidates(from: all, existing: [])
        XCTAssertNil(found.first { $0.name == "Dora Muster" }?.year)
        XCTAssertEqual(found.first { $0.name == "Eva Muster" }?.year, 1975)
    }

    func testImpossibleDaysAndEmptyNamesAreLeftOut() {
        let all = [
            contact("Leer Test", 2, 30), contact("  ", 1, 1), contact("Monat Test", 13, 1), contact("Gut Test", 2, 29)
        ]
        let found = ContactImport.candidates(from: all, existing: [])
        XCTAssertEqual(found.map(\.name), ["Gut Test"])
    }

    func testTheContactsAreSortedByName() {
        let found = ContactImport.candidates(from: [contact("Zoe Test", 1, 1), contact("Amy Test", 1, 2)], existing: [])
        XCTAssertEqual(found.map(\.name), ["Amy Test", "Zoe Test"])
    }

    func testAnImportedContactBecomesABirthdayWithAWeekOfNotice() {
        let draft = ContactImport.draft(for: contact("Clara Beispiel", 3, 9, 1975))
        XCTAssertEqual(draft.kind, .birthday)
        XCTAssertEqual(draft.remindDays, 7)
        XCTAssertEqual(draft.year, 1975)
        XCTAssertTrue(draft.isValid)
        XCTAssertFalse(draft.giftTask)
    }

    func testTheDemoContactsAreOfferedAndTheKnownOnesLeftOut() async throws {
        let all = try await DemoContacts().birthdays()
        let found = ContactImport.candidates(from: all, existing: DemoOccasions.initial)
        XCTAssertEqual(found.map(\.name), ["Clara Beispiel", "Dora Muster"], "Anna is known, 30 Feb does not exist")
    }

    func testImportingSavesAllAndLoadsOnce() async {
        let model = OccasionsModel(source: DemoDataSource())
        await model.load()
        let before = model.occasions.count
        let drafts = [
            OccasionDraft(name: "Clara Beispiel", month: 3, day: 9),
            OccasionDraft(name: "Dora Muster", month: 8, day: 30)
        ]
        let saved = await model.saveAll(drafts)
        XCTAssertEqual(saved, 2)
        XCTAssertEqual(model.occasions.count, before + 2)
    }

    func testImportingSkipsInvalidDraftsAndStopsOnAnError() async {
        let model = OccasionsModel(source: DemoDataSource())
        let saved = await model.saveAll([OccasionDraft(name: "", month: 1, day: 1), OccasionDraft(name: "Gut Test")])
        XCTAssertEqual(saved, 1)
        let failing = OccasionsModel(source: FailingSource())
        let none = await failing.saveAll([OccasionDraft(name: "Gut Test"), OccasionDraft(name: "Zwei Test")])
        XCTAssertEqual(none, 0)
        XCTAssertNotNil(failing.errorMessage)
    }

    func testTheAppExplainsWhyItReadsTheContacts() {
        let text = Bundle.main.object(forInfoDictionaryKey: "NSContactsUsageDescription") as? String
        XCTAssertFalse((text ?? "").isEmpty)
    }

    // MARK: Backup

    func testTheBackupHasTheOccasions() async throws {
        let data = try await FamilyBackup.make(from: DemoDataSource(), now: Date())
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let list = try XCTUnwrap(file["occasions"] as? [[String: Any]])
        XCTAssertEqual(list.compactMap { $0["name"] as? String }.sorted(), DemoOccasions.initial.map(\.name).sorted())
        let oma = try XCTUnwrap(list.first { ($0["name"] as? String) == "Oma Test" })
        XCTAssertEqual(oma["kind"] as? String, "deathday")
        XCTAssertEqual(oma["month"] as? Int, 11)
        XCTAssertEqual(file["version"] as? Int, 2, "an added list does not change the version")
    }
}
