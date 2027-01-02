import SwiftUI
import UIKit
import XCTest
@testable import FamilyPlanner

/// "I can hardly read the number at the bell and the notes on the coloured cards."
/// Small text needs a contrast of at least 4.5 : 1 to what is behind it (WCAG 2, level AA).
final class ReadabilityTests: XCTestCase {
    private let smallest = 4.5

    /// Relative luminance of a colour, as WCAG defines it.
    private func luminance(_ color: Color) -> Double {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        func linear(_ value: CGFloat) -> Double {
            let value = Double(value)
            return value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    private func contrast(_ one: Color, _ other: Color) -> Double {
        let values = [luminance(one), luminance(other)].sorted()
        return (values[1] + 0.05) / (values[0] + 0.05)
    }

    func testTheCalculationKnowsBlackOnWhite() {
        XCTAssertEqual(contrast(.black, .white), 21, accuracy: 0.1)
        XCTAssertLessThan(contrast(Theme.surface, Theme.peach), smallest, "the old number at the bell")
    }

    /// "The links in the forms are still blue."
    func testLinksAndSwitchesHaveTheGreenOfTheApp() throws {
        let tint = try XCTUnwrap(UIColor(named: "AccentColor"), "the system takes its colour from here")
        for (one, other) in zip(UIColor(Theme.accent).cgColor.components ?? [], tint.cgColor.components ?? []) {
            XCTAssertEqual(one, other, accuracy: 0.01)
        }
        XCTAssertGreaterThanOrEqual(contrast(Theme.accent, .white), smallest)
    }

    func testTheNumberAtTheBellCanBeRead() {
        XCTAssertGreaterThanOrEqual(contrast(Theme.surface, Theme.badge), smallest)
    }

    func testTheLetterOfEveryPersonCanBeRead() {
        for (index, color) in AssigneePalette.colors.enumerated() {
            XCTAssertGreaterThanOrEqual(contrast(Theme.text, color), smallest, "colour \(index)")
        }
    }

    func testWhatIsLateCanBeReadInTheLine() {
        XCTAssertGreaterThanOrEqual(contrast(Theme.badge, Theme.surface), smallest, "überfällig")
        XCTAssertGreaterThanOrEqual(contrast(Theme.muted, Theme.surface), smallest, "the rest of the line")
    }

    func testTheQuestionInTheWeekCanBeRead() {
        XCTAssertGreaterThanOrEqual(contrast(Theme.badge, Theme.badgeLight), smallest, "Wer holt ab?")
        XCTAssertGreaterThanOrEqual(contrast(Theme.surface, Theme.badge), smallest, "the question mark at the day")
    }

    func testTheFieldOfTodayAndThePastDaysCanBeRead() {
        XCTAssertGreaterThanOrEqual(contrast(Theme.text, Theme.butter), smallest, "date and weather of today")
        XCTAssertGreaterThanOrEqual(contrast(Theme.muted, Theme.background), smallest, "heading of a past day")
    }

    func testTheWeekendInTheStripCanBeRead() {
        XCTAssertGreaterThanOrEqual(contrast(Theme.muted, Theme.weekend), smallest, "Sa and So")
        XCTAssertGreaterThanOrEqual(contrast(Theme.text, Theme.weekend), smallest, "the day number")
    }

    func testTheNamesInTheMenuCanBeRead() {
        XCTAssertGreaterThanOrEqual(contrast(Theme.accent, Theme.sageLight), smallest, "the open page")
        XCTAssertGreaterThanOrEqual(contrast(Theme.muted, Theme.surface), smallest, "the other pages")
    }
}
