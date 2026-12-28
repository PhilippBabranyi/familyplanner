import XCTest
@testable import FamilyPlanner

/// "The seeds tell me what is new: 8 to buy, grandma's birthday in 4 days." (Design check, package 3.)
final class HomeNewsTests: XCTestCase {
    private var today: Date { WeekBuilder.date(fromISO: "2026-11-24", calendar: WeekBuilder.calendar())! }

    private func occasion(_ name: String, day: Int, month: Int = 11) -> Occasion {
        Occasion(id: name, name: name, kind: .birthday, month: month, day: day, year: nil, remindDays: 7)
    }

    private func task(_ id: String, for person: String?, _ status: TaskStatus = .open) -> TaskItem {
        TaskItem(id: id, title: id, assignee: person, due: "", status: status)
    }

    // MARK: Woche

    func testTheWeekSaysHowMuchIsAheadToday() {
        let way = DayWay(direction: .pickup, day: "2026-11-24")
        let question = HomeQuestion(way: way, time: .at(15, 20))
        let entry = DayEntry(id: "a", kind: .appointment("a"), title: "Termin")
        XCTAssertEqual(HomeNews.week(HomeDay(questions: [question], entries: [entry])), "2 heute")
        XCTAssertNil(HomeNews.week(HomeDay()))
    }

    // MARK: Aufgaben

    func testTheTasksOfTheSignedInPersonAreCounted() {
        let board = TaskBoard(tasks: [
            task("a", for: "Alex"), task("b", for: "Alex", .doing), task("c", for: "Alex", .done),
            task("d", for: "Sam"), task("e", for: nil)
        ])
        XCTAssertEqual(HomeNews.tasks(board, me: "Alex"), "2 offen")
        XCTAssertEqual(HomeNews.tasks(board, me: "Kim"), "1 neu", "nothing of her own, but one that nobody has")
        XCTAssertNil(HomeNews.tasks(TaskBoard(tasks: [task("d", for: "Sam")]), me: "Alex"))
        XCTAssertNil(HomeNews.tasks(TaskBoard(tasks: [task("d", for: "Sam")]), me: nil), "not known yet who I am")
    }

    // MARK: Anlässe

    func testTheNextOccasionIsAnnouncedWithItsFirstName() {
        XCTAssertEqual(HomeNews.occasions([occasion("Oma Test", day: 28)], today: today), "Oma in 4 Tagen")
        XCTAssertEqual(HomeNews.occasions([occasion("Oma Test", day: 25)], today: today), "Oma morgen")
        XCTAssertEqual(HomeNews.occasions([occasion("Oma Test", day: 24)], today: today), "Oma heute")
    }

    func testOnlyTheNextTwoWeeksAreNews() {
        XCTAssertEqual(HomeNews.occasions([occasion("Oma", day: 8, month: 12)], today: today), "Oma in 14 Tagen")
        XCTAssertNil(HomeNews.occasions([occasion("Oma", day: 9, month: 12)], today: today))
        XCTAssertNil(HomeNews.occasions([], today: today))
    }

    func testSeveralOnOneDayAreCounted() {
        let two = [occasion("Oma", day: 28), occasion("Ben", day: 28), occasion("Zoe", day: 30)]
        XCTAssertEqual(HomeNews.occasions(two, today: today), "2 in 4 Tagen")
    }

    func testALongNameIsLeftOutSoThatTheSeedFitsOnTheScreen() {
        XCTAssertEqual(HomeNews.occasions([occasion("Hochzeitstag", day: 28)], today: today), "in 4 Tagen")
    }

    // MARK: Listen

    private let shop = CustomList(id: "shop", name: "Wocheneinkauf", kind: .shopping)
    private let packing = CustomList(id: "pack", name: "Urlaub", kind: .packing)

    func testSomethingToBuyMakesItTheSeedOfTheShoppingList() {
        let seed = HomeListSeed(lists: [packing, shop], openCounts: ["shop": 8, "pack": 3])
        XCTAssertEqual(seed.title, "Einkauf")
        XCTAssertEqual(seed.news, "8 offen")
        XCTAssertEqual(seed.list, shop, "one tap opens the list")
    }

    func testTwoShoppingListsAreAddedUpAndLeadToTheOverview() {
        let other = CustomList(id: "diy", name: "Baumarkt", kind: .shopping)
        let seed = HomeListSeed(lists: [shop, other], openCounts: ["shop": 8, "diy": 2])
        XCTAssertEqual(seed.title, "Einkauf")
        XCTAssertEqual(seed.news, "10 offen")
        XCTAssertNil(seed.list)
    }

    func testWithNothingToBuyItIsTheSeedOfAllLists() {
        let seed = HomeListSeed(lists: [packing, shop], openCounts: ["pack": 3])
        XCTAssertEqual(seed.title, "Listen")
        XCTAssertEqual(seed.news, "3 offen")
        XCTAssertNil(seed.list)
        XCTAssertNil(HomeListSeed(lists: [shop], openCounts: [:]).news)
    }

    func testAnArchivedListIsNoNews() {
        var old = shop
        old.isArchived = true
        XCTAssertNil(HomeListSeed(lists: [old], openCounts: ["shop": 8]).news)
    }

    func testTheRowsOfTheDatabaseAreCountedByList() throws {
        let one = "11111111-1111-1111-1111-11111111111A", two = "22222222-2222-2222-2222-222222222222"
        let json = "[{\"list_id\":\"\(one.lowercased())\"},{\"list_id\":\"\(two)\"},{\"list_id\":\"\(one)\"}]"
        let rows = try JSONDecoder().decode([OpenListItemRow].self, from: Data(json.utf8))
        XCTAssertEqual(OpenListItemRow.counts(rows), [one: 2, two: 1], "with the ids as the app writes them")
    }
}

/// The numbers behind the seed "Einkauf".
@MainActor
final class ListNewsTests: XCTestCase {
    func testTheOpenItemsAreCountedAndTickingOneOffCountsDown() async throws {
        let model = ListsViewModel(source: DemoDataSource())
        let made = await model.create(name: "Wocheneinkauf", kind: .shopping)
        let list = try XCTUnwrap(made)
        for name in ["Mehl", "Hefe"] { await model.add(CustomListItemDraft(name: name), to: list) }
        await model.loadNews()
        XCTAssertEqual(model.openCounts, [list.id: 2])
        await model.toggle(model.content.items[0])
        await model.loadNews()
        XCTAssertEqual(model.openCounts, [list.id: 1])
        await model.toggle(model.content.items[1])
        await model.loadNews()
        XCTAssertEqual(model.openCounts, [:], "nothing left to buy")
    }

    func testTheKeptAnswersNeverOverwriteWhatIsThere() async throws {
        let source = DemoDataSource()
        let list = try await source.createList(name: "Wocheneinkauf", kind: .shopping)
        _ = try await source.addListItem(listId: list.id, draft: CustomListItemDraft(name: "Mehl"))
        let model = ListsViewModel(source: source)
        await model.loadNewsFromCache()
        XCTAssertEqual(model.openCounts, [list.id: 1])
        _ = try await source.addListItem(listId: list.id, draft: CustomListItemDraft(name: "Hefe"))
        await model.loadNewsFromCache()
        XCTAssertEqual(model.openCounts, [list.id: 1], "only the first time")
        await model.loadNews()
        XCTAssertEqual(model.openCounts, [list.id: 2])
    }
}
