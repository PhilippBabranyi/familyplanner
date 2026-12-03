import XCTest
@testable import FamilyPlanner

private final class FakeBadge: BadgeSetting {
    var counts: [Int] = []
    var fails = false

    func setBadgeCount(_ count: Int) async throws {
        if fails { throw URLError(.notConnectedToInternet) }
        counts.append(count)
    }
}

/// "The number on the icon is the number of open suggestions."
@MainActor
final class PushBadgeTests: XCTestCase {
    func testTheIconShowsTheNumberOfOpenSuggestions() async {
        let badge = FakeBadge()
        let model = InboxViewModel(source: DemoDataSource(), badge: badge)
        await model.load()
        XCTAssertEqual(badge.counts.last, DemoData.suggestions.count)
        XCTAssertGreaterThan(DemoData.suggestions.count, 0)
    }

    func testDecidingASuggestionLowersTheNumber() async {
        let badge = FakeBadge()
        let model = InboxViewModel(source: DemoDataSource(), badge: badge)
        await model.load()
        await model.decide("s1", .dismissed)
        XCTAssertEqual(badge.counts.last, DemoData.suggestions.count - 1)
    }

    func testNoOpenSuggestionsTakesTheNumberOffTheIcon() async {
        let badge = FakeBadge()
        await PushBadge.show(0, using: badge)
        XCTAssertEqual(badge.counts, [0])
    }

    func testMissingPermissionForNumbersDoesNotBreakAnything() async {
        let badge = FakeBadge()
        badge.fails = true
        await PushBadge.show(3, using: badge)
        XCTAssertTrue(badge.counts.isEmpty)
    }
}
