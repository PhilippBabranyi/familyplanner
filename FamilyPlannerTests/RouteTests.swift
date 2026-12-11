import XCTest
@testable import FamilyPlanner

/// "Einkauf and Listen belong in the permanent bar at the bottom, not hidden under Mehr."
final class RouteTests: XCTestCase {
    func testShoppingAndListsHaveTheirOwnButtonInTheBar() {
        XCTAssertEqual(Route.tabs, [.start, .week, .tasks, .shopping, .lists, .more])
    }

    func testShoppingAndListsAreHighlightedOnTheirOwnButton() {
        XCTAssertEqual(Route.shopping.tab, .shopping)
        XCTAssertEqual(Route.lists.tab, .lists)
    }

    func testDiagnosisStillLivesUnderMore() {
        XCTAssertEqual(Route.diagnosis.tab, .more)
        XCTAssertFalse(Route.tabs.contains(.diagnosis))
    }
}
