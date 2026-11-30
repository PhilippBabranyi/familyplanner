import XCTest
@testable import FamilyPlanner

/// "On Sunday I want to see how much cash the coming week needs, and what for."
final class WeekCashTests: XCTestCase {
    private func item(_ id: String, _ hour: Int, cash: Int?) -> WeekItem {
        WeekItem(id: id, time: .at(hour, 0), title: id, tag: cash.map { .cash(cents: $0) })
    }

    private func plan(_ items: [Weekday: [WeekItem]]) -> WeekPlan {
        WeekPlan(pickup: DemoData.weekPlan.pickup, itemsByDay: items)
    }

    func testListsOnlyItemsThatNeedCashInDayAndTimeOrder() {
        let week = plan([
            .friday: [item("Trip", 9, cash: 1500)],
            .monday: [item("Late", 17, cash: 500), item("Early", 8, cash: 200), item("Free", 10, cash: nil)]
        ])
        XCTAssertEqual(week.cashEntries.map(\.title), ["Early", "Late", "Trip"])
        XCTAssertEqual(week.cashEntries.map(\.day), [.monday, .monday, .friday])
    }

    func testEntriesAddUpToTheWeeklySum() {
        let week = plan([.tuesday: [item("A", 8, cash: 1250)], .thursday: [item("B", 8, cash: 750)]])
        XCTAssertEqual(week.cashEntries.map(\.cents).reduce(0, +), 2000)
        XCTAssertEqual(week.cashNeededCents, 2000)
    }

    func testWeekWithoutCashHasNoEntries() {
        XCTAssertTrue(plan([.monday: [item("Free", 8, cash: nil)]]).cashEntries.isEmpty)
    }

    func testZeroAmountIsNotListed() {
        XCTAssertTrue(plan([.monday: [item("Zero", 8, cash: 0)]]).cashEntries.isEmpty)
    }

    func testDemoWeekListsSixtyEuros() {
        XCTAssertEqual(DemoData.weekPlan.cashEntries.map(\.cents).reduce(0, +), 6000)
    }
}
