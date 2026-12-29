import XCTest
@testable import FamilyPlanner

@MainActor
final class NavigationTests: XCTestCase {
    private func model() -> WeekViewModel {
        let monday = WeekBuilder.date(fromISO: "2026-11-23", calendar: WeekBuilder.calendar()) ?? Date()
        return WeekViewModel(source: DemoDataSource(), now: monday)
    }

    func testATapOnANotificationShowsThatDayOnce() {
        let model = model()
        // 2026-12-02 is a Wednesday in the week after the shown one.
        model.focus(on: WeekBuilder.date(fromISO: "2026-12-02", calendar: WeekBuilder.calendar()) ?? Date())
        XCTAssertEqual(model.shownWeekOffset, 1)
        XCTAssertEqual(model.takeFocusedDay(), .wednesday)
        XCTAssertNil(model.takeFocusedDay())
    }

    func testGoingToTodayLeavesTheShownWeekAndPicksToday() {
        let model = model()
        model.showWeek(offsetBy: 3)
        model.goToToday()
        XCTAssertTrue(model.isShowingCurrentWeek)
        XCTAssertEqual(model.takeFocusedDay(), .monday)
    }
}

/// "When I look at another page and come back, everything is where I left it."
final class AppNavigationTests: XCTestCase {
    private let shopping = CustomList(id: "shop", name: "Einkauf", kind: .shopping)

    func testAnOpenListAndAnOpenPageUnderMoreSurviveOtherPages() {
        var navigation = AppNavigation()
        navigation.select(.lists)
        navigation.listPath = [shopping]
        navigation.open(.occasions)
        navigation.select(.week)
        XCTAssertEqual(navigation.listPath, [shopping])
        XCTAssertEqual(navigation.morePath, [.occasions])
        XCTAssertFalse(navigation.select(.lists), "it was not open")
        XCTAssertEqual(navigation.listPath, [shopping])
    }

    func testTappingTheOpenPageAgainLeadsToItsBeginningAndTouchesNoOtherPage() {
        var navigation = AppNavigation()
        navigation.open(.diagnosis)
        navigation.select(.lists)
        navigation.listPath = [shopping]
        XCTAssertTrue(navigation.select(.lists))
        XCTAssertEqual(navigation.listPath, [])
        XCTAssertEqual(navigation.morePath, [.diagnosis])
        navigation.select(.more)
        XCTAssertTrue(navigation.select(.more))
        XCTAssertEqual(navigation.morePath, [])
    }

    func testAPageUnderMoreOpensThereFromAnywhere() {
        var navigation = AppNavigation()
        for page in Route.allCases where !Route.tabs.contains(page) {
            navigation.select(.start)
            navigation.open(page)
            XCTAssertEqual(navigation.tab, .more)
            XCTAssertEqual(navigation.morePath, [page], "one step back leads to Mehr")
        }
    }

    /// The bell stands beside the name of a page, and on top of another page beside the way back.
    func testOnlyAnOpenListAndAPageUnderMoreLieOnTopOfAnother() {
        var navigation = AppNavigation()
        for page in Route.tabs {
            navigation.select(page)
            XCTAssertFalse(navigation.isOnSubpage, "\(page)")
        }
        navigation.select(.lists)
        navigation.listPath = [shopping]
        XCTAssertTrue(navigation.isOnSubpage)
        navigation.select(.week)
        XCTAssertFalse(navigation.isOnSubpage, "the list is still open, but not seen")
        navigation.open(.diagnosis)
        XCTAssertTrue(navigation.isOnSubpage)
    }

    func testAPageOfTheMenuOpensDirectly() {
        var navigation = AppNavigation()
        navigation.open(.tasks)
        XCTAssertEqual(navigation.tab, .tasks)
        XCTAssertEqual(navigation.morePath, [])
    }
}
