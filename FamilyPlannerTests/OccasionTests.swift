import XCTest
@testable import FamilyPlanner

/// "Birthdays, days of remembrance and anniversaries come back every year; the app tells me how long it is and
/// reminds me." All names are invented. 2026-12-01 is a Tuesday.
@MainActor
final class OccasionTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()

    private func day(_ iso: String) -> Date { WeekBuilder.date(fromISO: iso, calendar: calendar)! }

    private func occasion(
        _ name: String = "Anna Test", kind: OccasionKind = .birthday, month: Int = 12, day: Int = 8,
        year: Int? = 1980, remind: Int = 7
    ) -> Occasion {
        Occasion(id: name, name: name, kind: kind, month: month, day: day, year: year, remindDays: remind)
    }

    // MARK: When

    func testDaysUntilTheNextTime() {
        let today = day("2026-12-01")
        XCTAssertEqual(occasion(day: 8).daysUntil(from: today), 7)
        XCTAssertEqual(occasion(day: 1).daysUntil(from: today), 0, "today counts")
        XCTAssertEqual(occasion(day: 2).daysUntil(from: today), 1)
    }

    func testAnOccasionThatWasYesterdayComesNextYear() {
        let today = day("2026-12-01")
        XCTAssertEqual(occasion(month: 11, day: 30).daysUntil(from: today), 364)
        XCTAssertEqual(occasion(month: 11, day: 30).nextDate(from: today), day("2027-11-30"))
    }

    func testTheTimeOfDayDoesNotMatter() {
        let late = calendar.date(bySettingHour: 23, minute: 50, second: 0, of: day("2026-12-08"))!
        XCTAssertEqual(occasion(day: 8).daysUntil(from: late), 0)
    }

    func testTheNewYearIsFoundFromDecember() {
        XCTAssertEqual(occasion(month: 1, day: 3).nextDate(from: day("2026-12-27")), day("2027-01-03"))
        XCTAssertEqual(occasion(month: 1, day: 3).daysUntil(from: day("2026-12-27")), 7)
    }

    func testThe29thOfFebruaryIsCelebratedOnThe28thInOtherYears() {
        let leap = occasion(month: 2, day: 29)
        XCTAssertEqual(leap.nextDate(from: day("2027-02-01")), day("2027-02-28"))
        XCTAssertEqual(leap.nextDate(from: day("2027-03-01")), day("2028-02-29"))
        XCTAssertEqual(leap.nextDate(from: day("2028-02-01")), day("2028-02-29"))
        XCTAssertEqual(leap.date(in: 2100), day("2100-02-28"), "2100 is no leap year")
    }

    // MARK: Wording

    func testTheBirthdayLineSaysTheAgeIfTheYearIsKnown() {
        let today = day("2026-12-01")
        XCTAssertEqual(occasion(day: 1).dayText(from: today), "Heute Geburtstag, 46 Jahre")
        XCTAssertEqual(occasion(day: 2).dayText(from: today), "Morgen Geburtstag, 46 Jahre")
        XCTAssertEqual(occasion(day: 8).dayText(from: today), "In 7 Tagen Geburtstag, 46 Jahre")
        XCTAssertEqual(occasion(day: 8, year: nil).dayText(from: today), "In 7 Tagen Geburtstag")
    }

    func testTheAgeCountsFromTheYearOfTheNextTime() {
        // Born in 1980, on 2026-12-20 the next birthday is the 46th.
        XCTAssertEqual(occasion(day: 20).years(on: day("2026-12-20")), 46)
        // After this year's birthday the next one is next year: 47.
        let text = occasion(month: 11, day: 30).dayText(from: day("2026-12-01"))
        XCTAssertEqual(text, "In 364 Tagen Geburtstag, 47 Jahre")
    }

    func testAYearInTheFutureOrThisYearGivesNoAge() {
        XCTAssertNil(occasion(year: 2026).years(on: day("2026-12-08")), "a baby born this year is not 0 years")
        XCTAssertNil(occasion(year: 2030).years(on: day("2026-12-08")))
    }

    func testADayOfRemembranceIsQuietAndHasNoCake() {
        let oma = occasion("Oma Test", kind: .deathday, day: 1, year: 1940)
        XCTAssertEqual(oma.titleWithSymbol, "🕯️ Oma Test")
        XCTAssertEqual(oma.dayText(from: day("2026-12-01")), "Heute denken wir an dich")
        XCTAssertEqual(
            occasion("Oma Test", kind: .deathday, day: 8).dayText(from: day("2026-12-01")),
            "In 7 Tagen jährt sich der Todestag"
        )
        XCTAssertFalse(oma.titleWithSymbol.contains("🎂"))
    }

    func testAnniversaryAndOtherHaveTheirOwnSymbolAndWording() {
        let wedding = occasion("Hochzeit", kind: .anniversary, day: 1, year: 2016)
        XCTAssertEqual(wedding.titleWithSymbol, "💐 Hochzeit")
        XCTAssertEqual(wedding.dayText(from: day("2026-12-01")), "Heute Jahrestag, 10 Jahre")
        let other = occasion("Umzug", kind: .other, day: 2, year: nil)
        XCTAssertEqual(other.titleWithSymbol, "📅 Umzug")
        XCTAssertEqual(other.dayText(from: day("2026-12-01")), "Morgen")
    }

    // MARK: Order and start page

    func testTheNextOneComesFirstAndTheSameDayIsSortedByName() {
        let today = day("2026-12-01")
        let list = [
            occasion("Zoe Test", day: 8), occasion("Ben Test", month: 12, day: 2), occasion("Amy Test", day: 8),
            occasion("Alt Test", month: 11, day: 30)
        ]
        let names = OccasionPlan.sorted(list, from: today).map(\.name)
        XCTAssertEqual(names, ["Ben Test", "Amy Test", "Zoe Test", "Alt Test"])
    }

    func testOnlyTodayAndTheNextFewDaysShowOnTheStartPage() {
        let today = day("2026-12-01")
        let list = [occasion("Heute Test", day: 1), occasion("Morgen Test", day: 2), occasion("Bald Test", day: 3),
                    occasion("Spaeter Test", day: 4)]
        let lines = StartView.occasionLines(list, today: today)
        XCTAssertEqual(lines.count, 3)
        XCTAssertEqual(lines.first, "🎂 Heute Test · Heute Geburtstag, 46 Jahre")
        XCTAssertFalse(lines.contains { $0.contains("Spaeter") })
    }

    func testNothingComingUpMeansNoLines() {
        XCTAssertEqual(StartView.occasionLines([occasion(day: 20)], today: day("2026-12-01")), [])
    }

    func testTheStartPageDateHasTheYearAndTheOccasionDoesNotBreakIt() {
        XCTAssertEqual(StartView.dateTitle(for: day("2026-12-23")), "MITTWOCH · 23. DEZEMBER 2026")
    }

    // MARK: Draft

    func testADraftNeedsANameAndARealDay() {
        XCTAssertFalse(OccasionDraft(name: "  ").isValid)
        XCTAssertTrue(OccasionDraft(name: "Anna Test", month: 2, day: 29).isValid)
        XCTAssertFalse(OccasionDraft(name: "Anna Test", month: 2, day: 30).isValid)
        XCTAssertFalse(OccasionDraft(name: "Anna Test", month: 4, day: 31).isValid)
        XCTAssertFalse(OccasionDraft(name: "Anna Test", month: 13, day: 1).isValid)
        XCTAssertFalse(OccasionDraft(name: "Anna Test", remindDays: 61).isValid)
        XCTAssertFalse(OccasionDraft(name: "Anna Test", year: 1500).isValid)
        XCTAssertFalse(OccasionDraft(name: String(repeating: "x", count: 81)).isValid)
    }

    func testChangingTheMonthMovesADayThatDoesNotExistThere() {
        var draft = OccasionDraft(name: "Anna Test", month: 1, day: 31)
        draft.month = 4
        draft.fitDay()
        XCTAssertEqual(draft.day, 30)
        draft.month = 2
        draft.fitDay()
        XCTAssertEqual(draft.day, 29)
    }

    func testTheNameIsTrimmedAndAnOccasionTurnsIntoADraftAndBack() {
        XCTAssertEqual(OccasionDraft(name: "  Anna Test ").cleanName, "Anna Test")
        let original = occasion()
        XCTAssertEqual(OccasionDraft(original).id, original.id)
        XCTAssertEqual(OccasionDraft(original).year, 1980)
    }

    // MARK: Database row

    func testTheRowOfTheDatabaseTurnsIntoAnOccasion() throws {
        let json = #"{"id":"00000000-0000-0000-0000-00000000d001","name":"Anna Test","kind":"deathday","#
            + #""month":5,"day":17,"birth_year":null,"remind_days":3}"#
        let row = try JSONDecoder().decode(OccasionRow.self, from: Data(json.utf8))
        let made = row.makeOccasion()
        XCTAssertEqual(made.kind, .deathday)
        XCTAssertNil(made.year)
        XCTAssertEqual(made.remindDays, 3)
        XCTAssertEqual(made.day, 17)
    }

    func testAnUnknownKindFromTheDatabaseBecomesOther() throws {
        let json = #"{"id":"00000000-0000-0000-0000-00000000d001","name":"X","kind":"party","month":1,"day":1,"#
            + #""birth_year":2000,"remind_days":7}"#
        let row = try JSONDecoder().decode(OccasionRow.self, from: Data(json.utf8))
        XCTAssertEqual(row.makeOccasion().kind, .other)
    }

    func testRemovingTheYearIsSentAsNullSoItReallyGoesAway() throws {
        let write = OccasionWrite(
            familyId: UUID(), name: "Anna Test", kind: "birthday", month: 1, day: 1, birthYear: nil, remindDays: 7,
            giftTask: false
        )
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(write)) as? [String: Any]
        XCTAssertTrue(object?["birth_year"] is NSNull)
    }

    func testEveryRemindChoiceHasATextAndIsValid() {
        for days in OccasionFormSheet.remindChoices {
            XCTAssertFalse(OccasionFormSheet.remindTitle(days).isEmpty)
            XCTAssertTrue(OccasionDraft(name: "Anna Test", remindDays: days).isValid)
        }
    }
}

@MainActor
final class OccasionsModelTests: XCTestCase {
    private let today = WeekBuilder.date(fromISO: "2026-12-01", calendar: WeekBuilder.calendar())!

    private func model(_ source: FamilyDataSource = DemoDataSource()) -> OccasionsModel {
        OccasionsModel(source: source, now: { [today] in today })
    }

    func testLoadingFillsTheList() async {
        let model = model()
        XCTAssertFalse(model.hasLoaded)
        await model.load()
        XCTAssertTrue(model.hasLoaded)
        XCTAssertFalse(model.occasions.isEmpty)
    }

    func testANewOccasionIsSavedAndListed() async {
        let model = model()
        await model.load()
        let before = model.occasions.count
        let saved = await model.save(OccasionDraft(name: "Ben Test", month: 12, day: 2, year: 1990))
        XCTAssertTrue(saved)
        XCTAssertEqual(model.occasions.count, before + 1)
        XCTAssertEqual(model.sorted.first?.name, "Ben Test", "tomorrow comes first")
    }

    func testChangingAnOccasionReplacesItAndDoesNotAddOne() async {
        let model = model()
        await model.load()
        let first = model.occasions[0]
        var draft = OccasionDraft(first)
        draft.name = "Geaendert Test"
        let saved = await model.save(draft)
        XCTAssertTrue(saved)
        XCTAssertEqual(model.occasions.count, DemoOccasions.initial.count)
        XCTAssertTrue(model.occasions.contains { $0.id == first.id && $0.name == "Geaendert Test" })
    }

    func testAnInvalidDraftIsNotSaved() async {
        let model = model()
        await model.load()
        let before = model.occasions
        let saved = await model.save(OccasionDraft(name: "", month: 2, day: 30))
        XCTAssertFalse(saved)
        XCTAssertEqual(model.occasions, before)
    }

    func testDeletingRemovesTheOccasion() async {
        let model = model()
        await model.load()
        let id = model.occasions[0].id
        let deleted = await model.delete(id: id)
        XCTAssertTrue(deleted)
        XCTAssertFalse(model.occasions.contains { $0.id == id })
    }

    func testASourceThatCannotSaveShowsAnErrorAndKeepsTheList() async {
        let model = model(FailingSource())
        await model.load()
        let saved = await model.save(OccasionDraft(name: "Anna Test"))
        XCTAssertFalse(saved)
        XCTAssertNotNil(model.errorMessage)
    }

    func testTheKeptListIsShownAtOnceAndNeverReplacesTheRealOne() async {
        let model = model()
        await model.loadFromCache()
        XCTAssertTrue(model.hasLoaded)
        XCTAssertFalse(model.occasions.isEmpty)
        let ids = model.occasions.map(\.id)
        await model.loadFromCache()
        XCTAssertEqual(model.occasions.map(\.id), ids)
    }

    func testNothingKeptLeavesTheListUnloaded() async {
        let model = model(FailingSource())
        await model.loadFromCache()
        XCTAssertFalse(model.hasLoaded)
    }

    func testTheStartPageLooksOnlyAFewDaysAhead() async {
        let source = DemoDataSource()
        await source.setOccasions([
            Occasion(id: "a", name: "Heute Test", kind: .birthday, month: 12, day: 1, year: nil, remindDays: 0),
            Occasion(id: "b", name: "Weit Test", kind: .birthday, month: 12, day: 20, year: nil, remindDays: 0)
        ])
        let model = model(source)
        await model.load()
        XCTAssertEqual(model.comingUp.map(\.name), ["Heute Test"])
    }

    func testTheDemoOccasionsAreInventedPeopleOnly() {
        for occasion in DemoOccasions.initial {
            XCTAssertTrue(occasion.name.hasSuffix("Test") || occasion.name == "Hochzeitstag", occasion.name)
        }
    }
}
