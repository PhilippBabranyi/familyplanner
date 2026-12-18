import UIKit
import XCTest
@testable import FamilyPlanner

/// "I photograph an invitation and the suggestions appear in the bell."
@MainActor
final class PhotoSuggestionTests: XCTestCase {
    private func picture(_ width: CGFloat, _ height: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    // MARK: Shrinking

    func testABigPhotoIsShrunkToTheLimitAndKeepsItsShape() throws {
        let data = try XCTUnwrap(PhotoPreparation.jpeg(from: picture(4000, 3000)))
        let result = try XCTUnwrap(UIImage(data: data))
        XCTAssertEqual(result.size.width * result.scale, 1600, accuracy: 1)
        XCTAssertEqual(result.size.height * result.scale, 1200, accuracy: 1)
    }

    func testATallPhotoIsLimitedByItsHeight() throws {
        let data = try XCTUnwrap(PhotoPreparation.jpeg(from: picture(1500, 3000)))
        let result = try XCTUnwrap(UIImage(data: data))
        XCTAssertEqual(result.size.height * result.scale, 1600, accuracy: 1)
    }

    func testASmallPhotoIsNotEnlarged() throws {
        let data = try XCTUnwrap(PhotoPreparation.jpeg(from: picture(800, 600)))
        let result = try XCTUnwrap(UIImage(data: data))
        XCTAssertEqual(result.size.width * result.scale, 800, accuracy: 1)
    }

    func testTheResultIsAJPEGAndSmallEnoughToSend() throws {
        let data = try XCTUnwrap(PhotoPreparation.jpeg(from: picture(4000, 3000)))
        XCTAssertEqual(Array(data.prefix(2)), [0xFF, 0xD8])
        XCTAssertLessThan(data.count, 3 * 1024 * 1024)
    }

    func testNoPictureGivesNothing() {
        XCTAssertNil(PhotoPreparation.jpeg(from: nil))
        XCTAssertNil(PhotoPreparation.jpeg(fromData: nil))
        XCTAssertNil(PhotoPreparation.jpeg(fromData: Data([1, 2, 3])))
    }

    func testBytesFromTheLibraryAreConverted() throws {
        let png = try XCTUnwrap(picture(2400, 1800).pngData())
        let data = try XCTUnwrap(PhotoPreparation.jpeg(fromData: png))
        XCTAssertEqual(Array(data.prefix(2)), [0xFF, 0xD8])
    }

    func testThePhotoGoesToTheServerAsBase64Jpeg() throws {
        let body = PhotoIntakeBody(jpeg: Data([1, 2, 3]))
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(body)) as? [String: [String: String]]
        XCTAssertEqual(json?["image"]?["mediaType"], "image/jpeg")
        XCTAssertEqual(json?["image"]?["data"], "AQID")
    }

    // MARK: The bell

    func testAPhotoBecomesSuggestionsInTheBell() async {
        let source = DemoDataSource()
        let inbox = InboxViewModel(source: source)
        let handled = await inbox.suggest(fromPhoto: Data([1, 2, 3]))
        XCTAssertTrue(handled)
        XCTAssertEqual(inbox.suggestions.map(\.sender).filter { $0 == "Foto" }, ["Foto"])
        let sent = await source.submittedPhotos
        XCTAssertEqual(sent, [Data([1, 2, 3])])
        XCTAssertNil(inbox.pasteMessage)
    }

    func testAPhotoWithNothingToDoSaysSo() async {
        let source = DemoDataSource()
        await source.setTextOutcome(.nothingToDo)
        let inbox = InboxViewModel(source: source)
        let before = inbox.suggestions.count
        await inbox.suggest(fromPhoto: Data([1]))
        XCTAssertEqual(inbox.pasteMessage, "Auf dem Foto steht keine Aufgabe und kein Termin.")
        XCTAssertEqual(inbox.suggestions.count, before)
    }

    func testAFailingServerSaysTryAgainAndReportsNotHandled() async {
        let source = DemoDataSource()
        await source.setTextOutcome(.fails)
        let inbox = InboxViewModel(source: source)
        let handled = await inbox.suggest(fromPhoto: Data([1]))
        XCTAssertFalse(handled)
        XCTAssertEqual(inbox.pasteMessage, "Das hat nicht geklappt. Bitte gleich noch einmal versuchen.")
    }

    func testAnUnreadablePhotoIsNeverSent() async {
        let source = DemoDataSource()
        let inbox = InboxViewModel(source: source)
        for bad in [nil, Data()] {
            let handled = await inbox.suggest(fromPhoto: bad)
            XCTAssertTrue(handled)
            XCTAssertEqual(inbox.pasteMessage, "Das Foto konnte nicht gelesen werden. Bitte ein anderes versuchen.")
        }
        let sent = await source.submittedPhotos
        XCTAssertTrue(sent.isEmpty)
    }

    func testTheOldMessageIsClearedWhenAnewPhotoIsSent() async {
        let source = DemoDataSource()
        await source.setTextOutcome(.nothingToDo)
        let inbox = InboxViewModel(source: source)
        await inbox.suggest(fromPhoto: Data([1]))
        XCTAssertNotNil(inbox.pasteMessage)
        await source.setTextOutcome(.saved)
        await inbox.suggest(fromPhoto: Data([1]))
        XCTAssertNil(inbox.pasteMessage)
    }

    func testTheSourcesThatCannotReadPhotosFail() async {
        let inbox = InboxViewModel(source: FailingSource(error: URLError(.notConnectedToInternet)))
        let handled = await inbox.suggest(fromPhoto: Data([1]))
        XCTAssertFalse(handled)
    }
}
