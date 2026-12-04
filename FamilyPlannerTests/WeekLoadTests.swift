import XCTest
@testable import FamilyPlanner

/// "When I open the app, the home screen fills quickly: the week is asked for once, not twice."
@MainActor
final class WeekLoadTests: XCTestCase {
    func testTwoLoadsAtTheSameTimeAskTheServerOnce() async {
        let source = DemoDataSource(calendarDelay: .milliseconds(200))
        let model = WeekViewModel(source: source)
        async let first: Void = model.load()
        async let second: Void = model.load()
        _ = await (first, second)
        let loads = await source.calendarLoads
        XCTAssertEqual(loads, 1)
    }

    func testBothLoadsEndWithTheDataThere() async {
        let model = WeekViewModel(source: DemoDataSource(calendarDelay: .milliseconds(100)))
        async let first: Void = model.load()
        async let second: Void = model.load()
        _ = await (first, second)
        XCTAssertNotNil(model.lastLoadedAt)
        XCTAssertFalse(model.calendars.isEmpty)
    }

    /// A load that started before a change may not show the old state after it.
    func testALoadAfterASaveReallyAsksAgain() async {
        let source = DemoDataSource(calendarDelay: .milliseconds(300))
        let model = WeekViewModel(source: source)
        let running = Task { await model.load() }
        try? await Task.sleep(for: .milliseconds(50))
        _ = await model.deleteItem(id: "does-not-matter")
        await running.value
        let loads = await source.calendarLoads
        XCTAssertEqual(loads, 2)
    }

    func testALaterLoadAfterTheFirstOneFinishedAsksAgain() async {
        let source = DemoDataSource()
        let model = WeekViewModel(source: source)
        await model.load()
        await model.load()
        let loads = await source.calendarLoads
        XCTAssertEqual(loads, 2)
    }
}
