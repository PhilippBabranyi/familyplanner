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

/// "As soon as I have looked at it, the number on the icon is gone."
final class PushBadgeTests: XCTestCase {
    func testOpeningTheAppTakesTheNumberOffTheIcon() async {
        let badge = FakeBadge()
        await PushBadge.clear(using: badge)
        XCTAssertEqual(badge.counts, [0])
    }

    func testMissingPermissionForNumbersDoesNotBreakAnything() async {
        let badge = FakeBadge()
        badge.fails = true
        await PushBadge.clear(using: badge)
        XCTAssertTrue(badge.counts.isEmpty)
    }
}
