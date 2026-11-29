import Sentry
import XCTest
@testable import FamilyPlanner

/// The family's data is private: crash reports must carry no personal data and no screenshots.
final class CrashReportingTests: XCTestCase {
    private func configured() -> Options {
        let options = Options()
        CrashReporting.configure(options)
        return options
    }

    func testSendsNoPersonalData() {
        let options = configured()
        XCTAssertFalse(options.sendDefaultPii)
        XCTAssertFalse(options.attachScreenshot)
        XCTAssertFalse(options.attachViewHierarchy)
    }

    func testSendsNoRequestsAndNoTracing() {
        let options = configured()
        XCTAssertFalse(options.enableNetworkBreadcrumbs)
        XCTAssertFalse(options.enableCaptureFailedRequests)
        XCTAssertEqual(options.tracesSampleRate?.doubleValue, 0)
    }

    func testDropsBreadcrumbs() {
        let crumb = Breadcrumb(level: .info, category: "ui")
        crumb.message = "Dentist for Sam"
        XCTAssertNil(configured().beforeBreadcrumb?(crumb))
    }

    func testUsesTheProjectAddress() {
        XCTAssertEqual(configured().dsn, AppConfig.sentryDSN)
        XCTAssertTrue(AppConfig.sentryDSN.hasPrefix("https://"))
        XCTAssertTrue(AppConfig.sentryDSN.contains(".ingest."))
    }
}
