import XCTest

extension XCUIApplication {
    /// The way back in the bar at the top; the system draws it, so it has no identifier of ours.
    var backButton: XCUIElement { navigationBars.firstMatch.buttons.firstMatch }

    /// Taps the plus and chooses what to make: "appointment", "task", "list", "absence" or "occasion".
    func makeNew(_ choice: String, file: StaticString = #filePath, line: UInt = #line) {
        buttons["add-new"].tap()
        let row = buttons["new-\(choice)"]
        XCTAssertTrue(row.waitForExistence(timeout: 5), "the plus offers \(choice)", file: file, line: line)
        row.tap()
    }

    /// Types into the field at the bottom of the open list, one line after the other, and closes the keyboard.
    func addToList(_ lines: [String], file: StaticString = #filePath, line: UInt = #line) {
        let field = textFields["list-quick-add"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the list has its field", file: file, line: line)
        field.tap()
        for text in lines { typeText(text + "\n") }
        // Return on an empty line closes the keyboard.
        typeText("\n")
    }

    /// The entries of the open list with this name, whatever their amount is.
    func entries(_ name: String) -> XCUIElementQuery {
        buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH 'entry-' AND (label == %@ OR label BEGINSWITH %@)", name, name + ","
        ))
    }

    func entry(_ name: String) -> XCUIElement { entries(name).firstMatch }

    /// Where the name of a page stands. The menu has the same word, so the one at the top is taken. Its width says
    /// nothing, and in a list it is reported as high as the whole row with the air below: the name has the first 44
    /// points of it.
    func pageTitle(_ name: String, file: StaticString = #filePath, line: UInt = #line) -> CGRect {
        let texts = staticTexts.matching(NSPredicate(format: "label == %@", name))
        XCTAssertTrue(texts.firstMatch.waitForExistence(timeout: 5), "\(name) is missing", file: file, line: line)
        var frame = texts.allElementsBoundByIndex.map(\.frame).min { $0.minY < $1.minY } ?? .zero
        frame.size.height = min(frame.height, 44)
        return frame
    }

    /// Opens the menu of the list (sorting, archive, …) and chooses.
    func chooseInListMenu(_ title: String, file: StaticString = #filePath, line: UInt = #line) {
        descendants(matching: .any)["list-more"].firstMatch.tap()
        let choice = buttons[title]
        XCTAssertTrue(choice.waitForExistence(timeout: 5), "\(title) is in the menu", file: file, line: line)
        choice.tap()
    }

    /// The finger comes in from the left edge of the screen, as everywhere in iOS.
    func swipeBack() {
        let edge = coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5))
        let far = coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        edge.press(forDuration: 0.05, thenDragTo: far)
    }
}

extension XCTestCase {
    /// Keeps a picture of the screen for the design check.
    func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
