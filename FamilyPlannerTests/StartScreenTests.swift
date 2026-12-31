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

    func testASeedSwingsFromOneEndToTheOtherAndBack() {
        XCTAssertEqual(SeedMotion.position(at: 5, delay: 5), 0, accuracy: 0.001)
        XCTAssertEqual(SeedMotion.position(at: 5 + SeedMotion.duration / 2, delay: 5), 0.5, accuracy: 0.001)
        XCTAssertEqual(SeedMotion.position(at: 5 + SeedMotion.duration, delay: 5), 1, accuracy: 0.001)
        XCTAssertEqual(SeedMotion.position(at: 5 + 2 * SeedMotion.duration, delay: 5), 0, accuracy: 0.001)
    }

    func testAllSeedsKeepStartingAtDifferentMoments() {
        let delays = StartView.seedSpots.map(\.delay)
        XCTAssertEqual(Set(delays).count, delays.count)
    }
}

final class SeedSpreadTests: XCTestCase {
    func testTheSeedsReachDownFurtherAlongTheStem() {
        let rows = StartView.seedSpots.map(\.y)
        // Before the seeds covered 35 percent of the height; now they are spread over more of what is free.
        XCTAssertGreaterThanOrEqual((rows.max() ?? 0) - (rows.min() ?? 0), 0.37)
    }

    func testASmallPhoneShowsOneEntryLessSoThatTheSeedsKeepTheirRoom() {
        // The height without the status bar and the home indicator: iPhone 17 Pro, iPhone 13 mini, iPhone SE.
        XCTAssertEqual(StartView.entryLimit(height: 778), 3)
        XCTAssertEqual(StartView.entryLimit(height: 728), 3)
        XCTAssertEqual(StartView.entryLimit(height: 647), 2)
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

/// "The first button is called Home." That every button shows its name is checked in `BottomBarUITests`.
final class HomeTabTests: XCTestCase {
    func testTheFirstButtonIsCalledHome() {
        XCTAssertEqual(Route.start.title, "Home")
        XCTAssertEqual(Route.tabs.first, .start)
    }

    func testExactlyTheOpenPageIsHighlighted() {
        for open in Route.tabs {
            let highlighted = Route.tabs.filter { FloatingTabBar.isSelected($0, selection: open) }
            XCTAssertEqual(highlighted, [open])
        }
    }

    func testAPageUnderMoreHighlightsMore() {
        for page in [Route.diagnosis, .notifications, .occasions, .council] {
            XCTAssertEqual(Route.tabs.filter { FloatingTabBar.isSelected($0, selection: page) }, [.more])
        }
    }
}
