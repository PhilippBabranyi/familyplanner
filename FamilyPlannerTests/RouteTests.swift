import XCTest
@testable import FamilyPlanner

/// "Einkauf is just a kind of list: everything lives under Listen, in the permanent bar at the bottom."
final class RouteTests: XCTestCase {
    func testTheBarHasNoSeparateShoppingButton() {
        XCTAssertEqual(Route.tabs, [.start, .week, .tasks, .lists, .more])
        XCTAssertFalse(Route.allCases.map(\.title).contains("Einkauf"))
    }

    func testListsAreHighlightedOnTheirOwnButton() {
        XCTAssertEqual(Route.lists.tab, .lists)
    }

    func testDiagnosisStillLivesUnderMore() {
        XCTAssertEqual(Route.diagnosis.tab, .more)
        XCTAssertFalse(Route.tabs.contains(.diagnosis))
    }
}

/// "The dandelion shows floating links to everything that is in the bar."
final class StartSeedTests: XCTestCase {
    func testEveryButtonOfTheBarHasASeedOnTheDandelion() {
        XCTAssertEqual(Set(StartView.seedRoutes), Set(Route.tabs).subtracting([.start]))
    }

    func testNoSeedIsThereTwice() {
        XCTAssertEqual(StartView.seedRoutes.count, Set(StartView.seedRoutes).count)
    }
}
