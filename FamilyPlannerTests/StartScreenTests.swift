import XCTest
@testable import FamilyPlanner

/// "The seeds around the flower should be spread out more, and move stronger and faster."
final class SeedMotionTests: XCTestCase {
    func testTheSeedsDriftFasterThanBefore() {
        // Before: one swing took 6 seconds.
        XCTAssertLessThanOrEqual(SeedMotion.duration, 3.5)
    }

    func testTheSeedsSwayFurtherThanBefore() {
        // Before: 6 points to the side, 9 up, and a swing of 7 degrees from one end to the other.
        XCTAssertGreaterThanOrEqual(SeedMotion.sway.width, 14)
        XCTAssertGreaterThanOrEqual(abs(SeedMotion.sway.height), 18)
        XCTAssertGreaterThanOrEqual(SeedMotion.swing * 2, 14)
    }

    func testAllSeedsKeepStartingAtDifferentMoments() {
        let delays = StartView.seedSpots.map(\.delay)
        XCTAssertEqual(Set(delays).count, delays.count)
    }
}

final class SeedSpreadTests: XCTestCase {
    func testTheSeedsReachDownFurtherAlongTheStem() {
        let rows = StartView.seedSpots.map(\.y)
        // Before the seeds covered 35 percent of the height; now they are spread over more of it.
        XCTAssertGreaterThanOrEqual((rows.max() ?? 0) - (rows.min() ?? 0), 0.37)
    }

    func testThereIsNoSeedForShoppingAnymore() {
        XCTAssertEqual(Set(StartView.seedRoutes), [.week, .tasks, .lists, .more])
    }

    func testBothSidesOfTheFlowerHaveAtLeastTwoSeeds() {
        let spots = StartView.seedSpots
        XCTAssertGreaterThanOrEqual(spots.filter { $0.x < 0.5 }.count, 2)
        XCTAssertGreaterThanOrEqual(spots.filter { $0.x > 0.5 }.count, 2)
    }

    func testSeedsOnTheSameSideKeepTheirDistance() {
        for side in [true, false] {
            let rows = StartView.seedSpots.filter { ($0.x < 0.5) == side }.map(\.y).sorted()
            for (upper, lower) in zip(rows, rows.dropFirst()) {
                XCTAssertGreaterThanOrEqual(lower - upper, 0.17, "two seeds on one side must not touch")
            }
        }
    }

    func testNoSeedLeavesTheScreenOrHidesBehindTheStatusBar() {
        for spot in StartView.seedSpots {
            XCTAssertGreaterThanOrEqual(spot.x, 0.12)
            XCTAssertLessThanOrEqual(spot.x, 0.88)
            XCTAssertGreaterThanOrEqual(spot.y, 0.10)
        }
    }
}

/// "The first button is the only one without text. Let us call it Home."
final class HomeTabTests: XCTestCase {
    func testTheFirstButtonIsCalledHome() {
        XCTAssertEqual(Route.start.title, "Home")
        XCTAssertEqual(Route.tabs.first, .start)
    }

    func testTheSelectedButtonNamesItselfEvenOnTheStartScreen() {
        for selected in Route.tabs {
            XCTAssertTrue(FloatingTabBar.showsLabel(for: selected, selection: selected))
        }
    }

    func testOnlyTheSelectedButtonShowsItsName() {
        XCTAssertFalse(FloatingTabBar.showsLabel(for: .week, selection: .start))
        XCTAssertFalse(FloatingTabBar.showsLabel(for: .start, selection: .week))
    }

    func testAPageUnderMoreHighlightsMore() {
        XCTAssertTrue(FloatingTabBar.showsLabel(for: .more, selection: .diagnosis))
        XCTAssertFalse(FloatingTabBar.showsLabel(for: .start, selection: .diagnosis))
    }
}
