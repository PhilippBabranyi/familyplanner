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

/// "The dandelion shows floating links to what is in the bar. Mehr has no news, so Anlässe takes its place."
final class StartSeedTests: XCTestCase {
    func testThePagesOfTheBarAndTheOccasionsHaveASeedOnTheDandelion() {
        XCTAssertEqual(Set(StartView.seedRoutes), Set(Route.tabs).subtracting([.start, .more]).union([.occasions]))
    }

    func testNoSeedIsThereTwice() {
        XCTAssertEqual(StartView.seedRoutes.count, Set(StartView.seedRoutes).count)
    }
}
