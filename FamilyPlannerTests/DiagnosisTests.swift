import XCTest
@testable import FamilyPlanner

final class DiagnosisTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func report(
        sync: Date? = nil, allowed: Bool? = true, registered: Date? = nil, digest: DigestStatus? = nil
    ) -> [DiagnosisLine] {
        DiagnosisReport(
            appVersion: "1.0 (7)", lastSync: sync, pushAllowed: allowed, pushRegisteredAt: registered,
            digest: digest, now: now
        ).lines
    }

    private func line(_ title: String, in lines: [DiagnosisLine]) -> DiagnosisLine? {
        lines.first { $0.title == title }
    }

    func testShowsTheVersion() {
        XCTAssertEqual(line("App-Version", in: report())?.value, "1.0 (7)")
    }

    func testNoSyncYetIsAWarning() {
        XCTAssertEqual(line("Letzter Abgleich", in: report())?.level, .warning)
        let recent = now.addingTimeInterval(-60)
        XCTAssertEqual(line("Letzter Abgleich", in: report(sync: recent))?.level, .good)
    }

    func testPushStates() {
        XCTAssertEqual(line("Push", in: report(allowed: false))?.level, .warning)
        XCTAssertEqual(line("Push", in: report(allowed: true))?.value, "Dieses Gerät ist nicht angemeldet")
        XCTAssertEqual(line("Push", in: report(registered: now.addingTimeInterval(-300)))?.level, .good)
    }

    func testMissingDigestStatusIsAWarning() {
        let lines = report(digest: nil)
        XCTAssertEqual(line("Tägliche Hinweise", in: lines)?.level, .warning)
        XCTAssertNil(line("Letzter Lauf der Hinweise", in: lines))
    }

    func testDigestThatRanRecentlyIsFine() {
        let status = DigestStatus(lastRunAt: now.addingTimeInterval(-120), lastSentAt: nil)
        let lines = report(digest: status)
        XCTAssertEqual(line("Letzter Lauf der Hinweise", in: lines)?.level, .good)
        XCTAssertEqual(line("Letzte Hinweise gesendet", in: lines)?.value, "noch nie")
        XCTAssertNil(line("Letzter Fehler", in: lines))
    }

    func testDigestSilentForTooLongIsAWarning() {
        let status = DigestStatus(lastRunAt: now.addingTimeInterval(-2 * 3600))
        XCTAssertEqual(line("Letzter Lauf der Hinweise", in: report(digest: status))?.level, .warning)
    }

    func testLastErrorIsShown() {
        let status = DigestStatus(
            lastRunAt: now, lastErrorAt: now.addingTimeInterval(-60), lastError: "digest failed: db down"
        )
        let error = line("Letzter Fehler", in: report(digest: status))
        XCTAssertEqual(error?.level, .warning)
        XCTAssertTrue(error?.value.hasSuffix("digest failed: db down") ?? false)
    }

    func testParsesDatabaseTimes() {
        XCTAssertNotNil(DigestStatusRow.parse("2026-11-30T10:15:00.123456+00:00"))
        XCTAssertNotNil(DigestStatusRow.parse("2026-11-30T10:15:00Z"))
        XCTAssertNil(DigestStatusRow.parse("yesterday"))
    }
}
