import XCTest

/// "The app must be allowed to ask for alarms: iOS only shows the question if the app explains why."
final class InfoPlistTests: XCTestCase {
    func testTheAppExplainsWhyItNeedsAlarms() {
        let text = Bundle.main.object(forInfoDictionaryKey: "NSAlarmKitUsageDescription") as? String
        XCTAssertFalse((text ?? "").isEmpty)
    }
}
