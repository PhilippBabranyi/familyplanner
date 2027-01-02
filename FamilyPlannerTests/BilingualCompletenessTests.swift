import XCTest
@testable import FamilyPlanner

/// "Everything the app says exists in German and in English, also what the system asks on its own."
final class BilingualCompletenessTests: XCTestCase {
    private let permissionKeys = [
        "NSAlarmKitUsageDescription", "NSContactsUsageDescription", "NSCameraUsageDescription"
    ]

    override func tearDown() {
        LanguageManager.shared.language = .de
        super.tearDown()
    }

    private func strings(for language: String) -> [String: String] {
        guard let path = Bundle.main.path(
            forResource: "InfoPlist", ofType: "strings", inDirectory: nil, forLocalization: language
        ) else { return [:] }
        return NSDictionary(contentsOfFile: path) as? [String: String] ?? [:]
    }

    func testThePermissionQuestionsOfTheSystemExistInGermanAndEnglish() {
        let german = strings(for: "de")
        let english = strings(for: "en")
        for key in permissionKeys {
            XCTAssertFalse(german[key, default: ""].isEmpty, "\(key) is missing in German")
            XCTAssertFalse(english[key, default: ""].isEmpty, "\(key) is missing in English")
            XCTAssertNotEqual(german[key], english[key], "\(key) is not translated")
        }
    }

    func testTheMissingSQLHintIsEnglishInEnglish() {
        let texts = ["Could not find the table 'public.custom_lists'", "column custom_lists.kind does not exist"]
        for text in texts {
            LanguageManager.shared.language = .de
            let german = MissingMigration.detect(in: text)
            LanguageManager.shared.language = .en
            let english = MissingMigration.detect(in: text)
            XCTAssertNotNil(german, text)
            XCTAssertTrue(german?.hasPrefix("Tabelle") == true || german?.hasPrefix("Spalte") == true, text)
            XCTAssertTrue(english?.hasPrefix("table") == true || english?.hasPrefix("column") == true, text)
        }
    }
}
