import XCTest
@testable import FamilyPlanner

/// "If the server has not sent the daily hints for a long time, the app tells me without my looking for it."
@MainActor
final class DigestAlertTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_797_595_200)

    private func ago(_ hours: Double) -> Date { now.addingTimeInterval(-hours * 3600) }

    private func status(run: Double?, sent: Double? = nil, error: Double? = nil) -> DigestStatus {
        DigestStatus(
            lastRunAt: run.map(ago), lastSentAt: sent.map(ago), lastErrorAt: error.map(ago),
            lastError: error == nil ? nil : "boom"
        )
    }

    func testEverythingFineSaysNothing() {
        XCTAssertNil(DigestAlert.message(for: status(run: 0.1, sent: 5), now: now))
    }

    func testNothingKnownSaysNothing() {
        XCTAssertNil(DigestAlert.message(for: nil, now: now), "status not readable")
        XCTAssertNil(DigestAlert.message(for: status(run: nil), now: now), "never ran")
    }

    func testAServerThatStoppedRunningIsReported() throws {
        let text = try XCTUnwrap(DigestAlert.message(for: status(run: 5, sent: 6), now: now))
        XCTAssertTrue(text.hasPrefix("Die täglichen Hinweise laufen nicht mehr"), text)
    }

    func testOneSlowRunIsNotAnAlarm() {
        XCTAssertNil(DigestAlert.message(for: status(run: 2, sent: 6), now: now))
    }

    func testTheLimitIsThreeHours() {
        XCTAssertNil(DigestAlert.message(for: status(run: 2.9, sent: 6), now: now))
        XCTAssertNotNil(DigestAlert.message(for: status(run: 3.1, sent: 6), now: now))
    }

    func testAFreshErrorIsReported() {
        XCTAssertEqual(
            DigestAlert.message(for: status(run: 0.1, sent: 10, error: 0.2), now: now),
            "Beim Verschicken der Hinweise gab es einen Fehler."
        )
    }

    func testAnErrorThatIsOverAndDoneWithIsNotReported() {
        // The last send came after the error: it works again.
        XCTAssertNil(DigestAlert.message(for: status(run: 0.1, sent: 0.5, error: 2), now: now))
        // The error is old.
        XCTAssertNil(DigestAlert.message(for: status(run: 0.1, sent: 10, error: 5), now: now))
    }

    func testNoHintForOverTwoDaysIsReported() {
        XCTAssertEqual(
            DigestAlert.message(for: status(run: 0.1, sent: 50), now: now),
            "Seit über zwei Tagen wurde kein Hinweis verschickt."
        )
    }

    func testJustUnderTwoDaysIsFine() {
        XCTAssertNil(DigestAlert.message(for: status(run: 0.1, sent: 47), now: now))
    }

    func testAFamilyThatNeverGotAHintIsNotAlarmed() {
        XCTAssertNil(DigestAlert.message(for: status(run: 0.1, sent: nil), now: now))
    }

    func testTheStoppedServerComesBeforeTheOtherMessages() throws {
        let text = try XCTUnwrap(DigestAlert.message(for: status(run: 10, sent: 60, error: 10), now: now))
        XCTAssertTrue(text.hasPrefix("Die täglichen Hinweise laufen nicht mehr"), text)
    }

    // MARK: Checking when the app comes to the front

    func testTheWatchShowsTheMessageOfTheServer() async {
        let source = DemoDataSource()
        await source.setDigestStatus(status(run: 9, sent: 9))
        let watch = DigestWatch(source: source)
        await watch.check(now: now)
        XCTAssertNotNil(watch.message)
    }

    func testTheMessageGoesAwayWhenTheServerRunsAgain() async {
        let source = DemoDataSource()
        await source.setDigestStatus(status(run: 9, sent: 9))
        let watch = DigestWatch(source: source)
        await watch.check(now: now)
        await source.setDigestStatus(status(run: 0.1, sent: 0.2))
        await watch.check(now: now)
        XCTAssertNil(watch.message)
    }

    func testWithoutAStatusNothingIsShown() async {
        let watch = DigestWatch(source: DemoDataSource())
        await watch.check(now: now)
        XCTAssertNil(watch.message)
    }

    func testAFailingReadShowsNothing() async {
        let watch = DigestWatch(source: FailingSource())
        await watch.check(now: now)
        XCTAssertNil(watch.message)
    }
}
