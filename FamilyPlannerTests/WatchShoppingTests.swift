import XCTest
@testable import FamilyPlanner

/// "In the shop I look at my watch, see what is still missing and tick it off there."
@MainActor
final class WatchShoppingTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    private var now: Date {
        WeekBuilder.date(fromISO: "2026-12-03", calendar: calendar)?.addingTimeInterval(8 * 3600) ?? Date()
    }

    private func snapshot(_ items: [ShoppingItem]?) -> TodaySnapshot {
        TodaySnapshot.makeWithWeek(calendars: [CalendarData()], members: [], now: now, shopping: items)
    }

    private func item(_ id: String, _ name: String, _ group: ShoppingGroup = .other, basket: Bool = false,
                      quantity: String = "") -> ShoppingItem {
        ShoppingItem(id: id, name: name, quantity: quantity, group: group, isInBasket: basket)
    }

    // MARK: What the watch gets

    func testOnlyWhatIsStillToBuyIsSent() {
        let lines = snapshot([item("a", "Milch"), item("b", "Brot", basket: true)]).shopping
        XCTAssertEqual(lines?.map(\.name), ["Milch"])
    }

    func testTheOrderIsTheOneOfTheList() {
        let items = [item("a", "Seife", .household), item("b", "Äpfel", .produce), item("c", "Mehl", .baking)]
        XCTAssertEqual(snapshot(items).shopping?.map(\.name), ["Äpfel", "Mehl", "Seife"])
    }

    func testTheAmountComesAlong() {
        XCTAssertEqual(snapshot([item("a", "Tomaten", .produce, quantity: "500 g")]).shopping?.first?.quantity, "500 g")
    }

    func testAnEmptyListIsNotTheSameAsNoList() {
        XCTAssertEqual(snapshot([]).shopping, [])
        XCTAssertNil(snapshot(nil).shopping)
    }

    func testOnlyTheFirstFortyAreSent() {
        let many = (1...55).map { item("i\($0)", "Artikel \($0)") }
        XCTAssertEqual(snapshot(many).shopping?.count, TodaySnapshot.shoppingLimit)
        XCTAssertEqual(snapshot(many).shopping?.first?.name, "Artikel 1")
    }

    func testTheDaysOfTheWeekDoNotCarryTheList() {
        let days = snapshot([item("a", "Milch")]).days ?? []
        XCTAssertFalse(days.isEmpty)
        XCTAssertTrue(days.allSatisfy { $0.shopping == nil })
    }

    func testTheListSurvivesTheTripToTheWatch() throws {
        let sent = snapshot([item("a", "Milch", quantity: "2 l")])
        let back = try JSONDecoder().decode(TodaySnapshot.self, from: JSONEncoder().encode(sent))
        XCTAssertEqual(back.shopping, sent.shopping)
    }

    func testAnOldSnapshotWithoutTheListStillOpens() throws {
        let old = #"{"dayTitle":"Montag","madeAt":0,"entries":[],"holiday":null,"pickup":null,"cash":null}"#
        XCTAssertNil(try JSONDecoder().decode(TodaySnapshot.self, from: Data(old.utf8)).shopping)
    }

    // MARK: Ticking on the watch

    func testATapTakesTheItemOffTheListAtOnce() {
        let bought = snapshot([item("a", "Milch"), item("b", "Brot")]).boughtOff(shoppingId: "a")
        XCTAssertEqual(bought.shopping?.map(\.id), ["b"])
    }

    func testBuyingTheLastItemLeavesAnEmptyList() {
        XCTAssertEqual(snapshot([item("a", "Milch")]).boughtOff(shoppingId: "a").shopping, [])
    }

    func testAnUnknownItemChangesNothing() {
        let before = snapshot([item("a", "Milch")])
        XCTAssertEqual(before.boughtOff(shoppingId: "zzz"), before)
    }

    func testWithoutAListNothingHappens() {
        XCTAssertNil(snapshot(nil).boughtOff(shoppingId: "a").shopping)
    }

    func testTickingATaskKeepsTheShoppingList() {
        let kept = snapshot([item("a", "Milch")]).completing(taskId: "none")
        XCTAssertEqual(kept.shopping?.map(\.id), ["a"])
    }

    func testTheMessageToThePhoneSurvivesTheTrip() {
        let command = WatchCommand.putInBasket(id: "a")
        XCTAssertEqual(WatchCommand(userInfo: command.userInfo), command)
    }

    func testAMessageWithoutAnItemIsIgnored() {
        XCTAssertNil(WatchCommand(userInfo: ["command": "putInBasket"]))
        XCTAssertNil(WatchCommand(userInfo: ["command": "putInBasket", "id": ""]))
    }

    // MARK: What the phone does with it

    func testTheItemGoesIntoTheBasket() async {
        let model = ShoppingViewModel(source: DemoDataSource())
        await model.load()
        let done = await model.putInBasket(id: "tomatoes")
        XCTAssertTrue(done)
        XCTAssertEqual(model.list.items.first { $0.id == "tomatoes" }?.isInBasket, true)
    }

    func testTheListIsLoadedFirstWhenThePhoneHasNotSeenItYet() async {
        let model = ShoppingViewModel(source: DemoDataSource())
        let done = await model.putInBasket(id: "apples")
        XCTAssertTrue(done)
        XCTAssertEqual(model.list.items.first { $0.id == "apples" }?.isInBasket, true)
    }

    func testAnItemThatIsAlreadyInTheBasketStaysThere() async {
        let model = ShoppingViewModel(source: DemoDataSource())
        await model.load()
        let done = await model.putInBasket(id: "flour")
        XCTAssertTrue(done)
        XCTAssertEqual(model.list.items.first { $0.id == "flour" }?.isInBasket, true, "not ticked back out")
    }

    func testAnItemThatIsGoneCountsAsDone() async {
        let model = ShoppingViewModel(source: DemoDataSource())
        let done = await model.putInBasket(id: "does-not-exist")
        XCTAssertTrue(done, "no use trying again")
    }

    func testWithoutNetworkTheRequestIsKeptForLater() async {
        let model = ShoppingViewModel(source: FailingSource())
        let done = await model.putInBasket(id: "tomatoes")
        XCTAssertFalse(done)
    }

    func testAFailedSaveGivesTheItemBackAndKeepsTheRequest() async {
        let model = ShoppingViewModel(source: ReadOnlySource())
        await model.load()
        let done = await model.putInBasket(id: "tomatoes")
        XCTAssertFalse(done)
        XCTAssertEqual(model.list.items.first { $0.id == "tomatoes" }?.isInBasket, false)
    }

    func testTheHandlerNeedsTheShoppingList() async {
        let inbox = InboxViewModel(source: DemoDataSource())
        let without = WatchCommandHandler(tasks: nil, inbox: inbox)
        let notDone = await without.perform(.putInBasket(id: "tomatoes"))
        XCTAssertFalse(notDone, "kept until the phone is ready")
        let model = ShoppingViewModel(source: DemoDataSource())
        let with = WatchCommandHandler(tasks: nil, inbox: inbox, shopping: model)
        let done = await with.perform(.putInBasket(id: "tomatoes"))
        XCTAssertTrue(done)
    }

    // MARK: The watch is told about changes

    func testBuyingAddingAndTickingTellTheWatch() async {
        let model = ShoppingViewModel(source: DemoDataSource())
        var told = 0
        model.afterChange = { told += 1 }
        await model.load()
        XCTAssertEqual(told, 0, "loading changes nothing")
        await model.toggle("tomatoes")
        await model.add(name: "Brot")
        _ = await model.putInBasket(id: "apples")
        XCTAssertEqual(told, 3)
    }

    func testNothingIsToldWhenNothingChanged() async {
        let model = ShoppingViewModel(source: DemoDataSource())
        var told = 0
        model.afterChange = { told += 1 }
        await model.load()
        _ = await model.putInBasket(id: "flour")
        XCTAssertEqual(told, 0)
    }
}
