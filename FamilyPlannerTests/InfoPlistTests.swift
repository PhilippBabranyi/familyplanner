import XCTest

/// "The app must be allowed to ask for alarms: iOS only shows the question if the app explains why."
final class InfoPlistTests: XCTestCase {
    func testTheAppExplainsWhyItNeedsAlarms() {
        let text = Bundle.main.object(forInfoDictionaryKey: "NSAlarmKitUsageDescription") as? String
        XCTAssertFalse((text ?? "").isEmpty)
    }

    /// "On my wife's phone the typed text is white." The app paints its own light colours (cream background, light
    /// fields). With dark mode on the phone the system text turned white on cream. The app is light only.
    func testTheAppIsAlwaysShownInTheLightLook() {
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "UIUserInterfaceStyle") as? String, "Light")
    }
}
