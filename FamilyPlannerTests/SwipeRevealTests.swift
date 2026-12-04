import XCTest
@testable import FamilyPlanner

/// "I swipe an entry to the left, a Löschen button appears, and it stays when I let go."
final class SwipeRevealTests: XCTestCase {
    private let width = SwipeReveal.actionWidth

    func testAShortSwipeSpringsBack() {
        var swipe = SwipeReveal()
        XCTAssertEqual(swipe.offset(dragging: -30), -30)
        swipe.end(translation: -30)
        XCTAssertFalse(swipe.isOpen)
        XCTAssertEqual(swipe.offset(dragging: 0), 0)
    }

    func testALongSwipeOpensTheButtonAndKeepsItOpen() {
        var swipe = SwipeReveal()
        swipe.end(translation: -60)
        XCTAssertTrue(swipe.isOpen)
        XCTAssertEqual(swipe.offset(dragging: 0), -width)
    }

    func testTheEntryCannotBeDraggedFartherThanTheButton() {
        XCTAssertEqual(SwipeReveal().offset(dragging: -500), -width)
    }

    func testSwipingToTheRightOfAClosedEntryDoesNothing() {
        XCTAssertEqual(SwipeReveal().offset(dragging: 80), 0)
    }

    func testSwipingBackCoversTheButtonAgain() {
        var swipe = SwipeReveal()
        swipe.end(translation: -60)
        swipe.end(translation: 70)
        XCTAssertFalse(swipe.isOpen)
    }

    func testAShortSwipeBackLeavesTheButtonOpen() {
        var swipe = SwipeReveal()
        swipe.end(translation: -60)
        swipe.end(translation: 20)
        XCTAssertTrue(swipe.isOpen)
    }

    func testOnlyAClearlySidewaysMovementCountsAsASwipe() {
        XCTAssertTrue(SwipeReveal.isSideways(CGSize(width: -30, height: 5)))
        XCTAssertFalse(SwipeReveal.isSideways(CGSize(width: -30, height: 25)))
        XCTAssertFalse(SwipeReveal.isSideways(CGSize(width: -4, height: 0)))
    }

    /// The week screen changes the day on a sideways swipe. A swipe on an entry belongs to the entry.
    func testASwipeOnAnEntryDoesNotAlsoChangeTheDay() {
        let claim = SwipeClaim()
        claim.claim()
        XCTAssertTrue(claim.consume())
        XCTAssertFalse(claim.consume())
    }

    func testWithoutAClaimTheDayMayChange() {
        XCTAssertFalse(SwipeClaim().consume())
    }
}
