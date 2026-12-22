import XCTest
@testable import FamilyPlanner

/// "On the watch I see my lists, for example Weihnachten, with what is still open, and tick it off there."
@MainActor
final class WatchListsTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    private var now: Date {
        WeekBuilder.date(fromISO: "2026-12-03", calendar: calendar)?.addingTimeInterval(8 * 3600) ?? Date()
    }

    private func list(_ id: String, _ name: String, _ kind: CustomListKind = .general) -> CustomList {
        CustomList(id: id, name: name, kind: kind)
    }

    private func item(_ id: String, _ name: String, section: String = "", done: Bool = false,
                      quantity: String = "") -> CustomListItem {
        CustomListItem(id: id, name: name, quantity: quantity, section: section, isDone: done)
    }

    private func snapshot(_ lists: [TodaySnapshot.WatchList]?) -> TodaySnapshot {
        TodaySnapshot.makeWithWeek(calendars: [CalendarData()], members: [], now: now, lists: lists)
    }

    private func watchLists(_ pairs: [(CustomList, [CustomListItem])]) -> [TodaySnapshot.WatchList] {
        TodaySnapshot.watchLists(pairs.map { (list: $0.0, items: $0.1) })
    }

    // MARK: What the watch gets

    func testTheListWithItsOpenItemsIsSent() {
        let lists = watchLists([(list("w", "Weihnachten"), [item("a", "Kerzen"), item("b", "Gans", done: true)])])
        XCTAssertEqual(lists.map(\.name), ["Weihnachten"])
        XCTAssertEqual(lists.first?.lines.map(\.name), ["Kerzen"], "only what is still open")
    }

    func testEveryListIsSentEvenIfNothingIsOpen() {
        let lists = watchLists([
            (list("w", "Weihnachten"), [item("a", "Kerzen", done: true)]), (list("p", "Packen"), [])
        ])
        XCTAssertEqual(lists.map(\.name), ["Weihnachten", "Packen"])
        XCTAssertEqual(lists.map(\.lines.count), [0, 0])
    }

    func testTheOrderOfTheListsIsTheOneOfTheApp() {
        let lists = watchLists([(list("b", "B"), []), (list("a", "A"), []), (list("c", "C"), [])])
        XCTAssertEqual(lists.map(\.name), ["B", "A", "C"])
    }

    func testItemsWithoutHeadingComeFirstThenTheHeadingsAsInTheApp() {
        let items = [
            item("1", "Seife", section: "Haushalt"), item("2", "Milch"), item("3", "Äpfel", section: "Obst"),
            item("4", "Brot"), item("5", "Waschmittel", section: "Haushalt")
        ]
        let names = watchLists([(list("s", "Einkauf", .shopping), items)]).first?.lines.map(\.name)
        XCTAssertEqual(names, ["Milch", "Brot", "Seife", "Waschmittel", "Äpfel"])
    }

    func testTheAmountComesAlong() {
        let lists = watchLists([(list("s", "Einkauf"), [item("a", "Tomaten", quantity: "500 g")])])
        XCTAssertEqual(lists.first?.lines.first?.quantity, "500 g")
    }

    func testEveryKindOfListHasItsIcon() {
        let lists = watchLists([
            (list("1", "A", .shopping), []), (list("2", "B", .packing), []),
            (list("3", "C", .tasks), []), (list("4", "D", .general), [])
        ])
        XCTAssertEqual(lists.map(\.icon), ["cart", "suitcase", "checklist", "list.bullet"])
    }

    func testOnlyTheFirstFortyItemsOfAListAreSent() {
        let many = (1...55).map { item("i\($0)", "Artikel \($0)") }
        let lines = watchLists([(list("w", "Weihnachten"), many)]).first?.lines
        XCTAssertEqual(lines?.count, TodaySnapshot.listLineLimit)
        XCTAssertEqual(lines?.first?.name, "Artikel 1")
    }

    func testOnlyTheFirstTwelveListsAreSent() {
        let pairs = (1...15).map { (list("l\($0)", "Liste \($0)"), [CustomListItem]()) }
        XCTAssertEqual(watchLists(pairs).count, TodaySnapshot.watchListLimit)
    }

    func testAnEmptyOverviewIsNotTheSameAsNoOverview() {
        XCTAssertEqual(snapshot([]).lists, [])
        XCTAssertNil(snapshot(nil).lists)
    }

    func testTheDaysOfTheWeekDoNotCarryTheLists() {
        let days = snapshot(watchLists([(list("w", "Weihnachten"), [item("a", "Kerzen")])])).days ?? []
        XCTAssertFalse(days.isEmpty)
        XCTAssertTrue(days.allSatisfy { $0.lists == nil })
    }

    func testTheListsSurviveTheTripToTheWatch() throws {
        let sent = snapshot(watchLists([(list("w", "Weihnachten", .shopping), [item("a", "Kerzen", quantity: "4")])]))
        let back = try JSONDecoder().decode(TodaySnapshot.self, from: JSONEncoder().encode(sent))
        XCTAssertEqual(back.lists, sent.lists)
    }

    func testAnOldSnapshotWithoutListsStillOpens() throws {
        let old = #"{"dayTitle":"Montag","madeAt":0,"entries":[],"holiday":null,"pickup":null,"cash":null}"#
        XCTAssertNil(try JSONDecoder().decode(TodaySnapshot.self, from: Data(old.utf8)).lists)
    }

    func testAnOldSnapshotWithTheOldShoppingListStillOpens() throws {
        let old = #"{"dayTitle":"Montag","madeAt":0,"entries":[],"shopping":[{"id":"a","name":"Milch","quantity":""}]}"#
        let snapshot = try JSONDecoder().decode(TodaySnapshot.self, from: Data(old.utf8))
        XCTAssertNil(snapshot.lists, "the old list is not shown any more")
    }

    // MARK: Ticking on the watch

    func testATapTakesTheItemOffItsListAtOnce() {
        let sent = snapshot(watchLists([(list("w", "Weihnachten"), [item("a", "Kerzen"), item("b", "Gans")])]))
        XCTAssertEqual(sent.ticked(listItemId: "a").lists?.first?.lines.map(\.id), ["b"])
    }

    func testOnlyTheListOfThatItemChanges() {
        let sent = snapshot(watchLists([
            (list("w", "Weihnachten"), [item("a", "Kerzen")]), (list("p", "Packen"), [item("b", "Schal")])
        ]))
        let after = sent.ticked(listItemId: "a").lists
        XCTAssertEqual(after?.map(\.lines.count), [0, 1])
        XCTAssertEqual(after?.map(\.name), ["Weihnachten", "Packen"], "the emptied list stays")
    }

    func testAnUnknownItemChangesNothing() {
        let sent = snapshot(watchLists([(list("w", "Weihnachten"), [item("a", "Kerzen")])]))
        XCTAssertEqual(sent.ticked(listItemId: "zzz"), sent)
    }

    func testWithoutListsNothingHappens() {
        XCTAssertNil(snapshot(nil).ticked(listItemId: "a").lists)
    }

    func testTickingATaskKeepsTheLists() {
        let sent = snapshot(watchLists([(list("w", "Weihnachten"), [item("a", "Kerzen")])]))
        XCTAssertEqual(sent.completing(taskId: "none").lists, sent.lists)
    }

    func testTheOpenCountAddsUpAllLists() {
        let sent = snapshot(watchLists([
            (list("w", "Weihnachten"), [item("a", "Kerzen"), item("b", "Gans")]),
            (list("p", "Packen"), [item("c", "Schal")])
        ]))
        XCTAssertEqual(sent.openListItemCount, 3)
        XCTAssertEqual(snapshot([]).openListItemCount, 0)
    }

    func testTheMessageToThePhoneSurvivesTheTrip() {
        let command = WatchCommand.tickListItem(id: "a")
        XCTAssertEqual(WatchCommand(userInfo: command.userInfo), command)
    }

    func testAMessageWithoutAnItemIsIgnored() {
        XCTAssertNil(WatchCommand(userInfo: ["command": "tickListItem"]))
        XCTAssertNil(WatchCommand(userInfo: ["command": "tickListItem", "id": ""]))
    }

    func testTheOldShoppingMessageIsNotUnderstoodAnyMore() {
        XCTAssertNil(WatchCommand(userInfo: ["command": "putInBasket", "id": "a"]))
    }

    // MARK: What the phone does with it

    private struct Fixture {
        let demo: DemoDataSource
        let list: CustomList
        let item: CustomListItem
    }

    private func demoWithList() async throws -> Fixture {
        let demo = DemoDataSource()
        let created = try await demo.createList(name: "Weihnachten", kind: .general)
        let added = try await demo.addListItem(listId: created.id, draft: CustomListItemDraft(name: "Kerzen"))
        return Fixture(demo: demo, list: created, item: added)
    }

    func testTheTickedItemIsDone() async throws {
        let fixture = try await demoWithList()
        let (demo, list, item) = (fixture.demo, fixture.list, fixture.item)
        let model = ListsViewModel(source: demo)
        let done = await model.tick(itemId: item.id)
        XCTAssertTrue(done)
        let stored = try await demo.loadListItems(listId: list.id)
        XCTAssertEqual(stored.first?.isDone, true)
    }

    func testAnItemThatIsAlreadyDoneStaysDone() async throws {
        let fixture = try await demoWithList()
        let (demo, list, item) = (fixture.demo, fixture.list, fixture.item)
        try await demo.setListItemDone(id: item.id, done: true)
        let model = ListsViewModel(source: demo)
        let done = await model.tick(itemId: item.id)
        XCTAssertTrue(done)
        let stored = try await demo.loadListItems(listId: list.id)
        XCTAssertEqual(stored.first?.isDone, true, "not ticked back out")
    }

    func testWithoutNetworkTheRequestIsKeptForLater() async {
        let done = await ListsViewModel(source: FailingSource()).tick(itemId: "a")
        XCTAssertFalse(done)
    }

    func testTheHandlerNeedsTheLists() async throws {
        let fixture = try await demoWithList()
        let (demo, item) = (fixture.demo, fixture.item)
        let inbox = InboxViewModel(source: demo)
        let notDone = await WatchCommandHandler(tasks: nil, inbox: inbox).perform(.tickListItem(id: item.id))
        XCTAssertFalse(notDone, "kept until the phone is ready")
        let handler = WatchCommandHandler(tasks: nil, inbox: inbox, lists: ListsViewModel(source: demo))
        let done = await handler.perform(.tickListItem(id: item.id))
        XCTAssertTrue(done)
    }

    // MARK: The watch is told about changes

    func testChangesInTheListsTellTheWatch() async throws {
        let fixture = try await demoWithList()
        let (demo, list, item) = (fixture.demo, fixture.list, fixture.item)
        let model = ListsViewModel(source: demo)
        var told = 0
        model.afterChange = { told += 1 }
        await model.load()
        await model.open(list)
        XCTAssertEqual(told, 0, "loading changes nothing")
        await model.toggle(item)
        await model.add(CustomListItemDraft(name: "Gans"), to: list)
        await model.remove(item)
        _ = await model.rename(list, to: "Weihnachten 2026")
        _ = await model.create(name: "Packen")
        XCTAssertEqual(told, 5)
    }

    func testTickingOnTheWatchTellsTheWatchAgain() async throws {
        let fixture = try await demoWithList()
        let (demo, item) = (fixture.demo, fixture.item)
        let model = ListsViewModel(source: demo)
        var told = 0
        model.afterChange = { told += 1 }
        _ = await model.tick(itemId: item.id)
        XCTAssertEqual(told, 1)
    }

    // MARK: Loading for the watch

    func testTheLoaderBuildsTheListsFromTheData() async throws {
        let demo = try await demoWithList().demo
        let lists = await WatchLists.load(from: demo)
        XCTAssertEqual(lists?.map(\.name), ["Weihnachten"])
        XCTAssertEqual(lists?.first?.lines.map(\.name), ["Kerzen"])
    }

    func testTheLoaderGivesNothingWhenTheListsCannotBeRead() async {
        let lists = await WatchLists.load(from: FailingSource())
        XCTAssertNil(lists, "no list is better than a wrong one")
    }
}
