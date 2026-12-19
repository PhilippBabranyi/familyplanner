import XCTest
@testable import FamilyPlanner

/// "I share a photo or a WhatsApp text with the Familienplaner: it is read the next time the app is open."
@MainActor
final class ShareInboxTests: XCTestCase {
    private func box() throws -> ShareInbox {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return ShareInbox(directory: url)
    }

    private func at(_ seconds: Double) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + seconds) }

    // MARK: The folder

    func testATextIsKeptAndComesBackTrimmed() throws {
        let box = try box()
        XCTAssertTrue(box.add(text: "  Freitag Sporttag  \n"))
        XCTAssertEqual(box.items().map(\.content), [.text("Freitag Sporttag")])
    }

    func testAPhotoIsKeptByteForByte() throws {
        let box = try box()
        XCTAssertTrue(box.add(photo: Data([1, 2, 3])))
        XCTAssertEqual(box.items().map(\.content), [.photo(Data([1, 2, 3]))])
    }

    func testEmptyThingsAreNotKept() throws {
        let box = try box()
        XCTAssertFalse(box.add(text: " \n "))
        XCTAssertFalse(box.add(photo: Data()))
        XCTAssertTrue(box.items().isEmpty)
    }

    func testATooLongTextIsNotKept() throws {
        let box = try box()
        XCTAssertFalse(box.add(text: String(repeating: "a", count: ShareInbox.maxTextCharacters + 1)))
        XCTAssertTrue(box.add(text: String(repeating: "a", count: ShareInbox.maxTextCharacters)))
    }

    func testTheOldestComesFirst() throws {
        let box = try box()
        box.add(text: "zweites", now: at(10))
        box.add(photo: Data([9]), now: at(5))
        box.add(text: "drittes", now: at(20))
        XCTAssertEqual(box.items().map(\.content), [.photo(Data([9])), .text("zweites"), .text("drittes")])
    }

    func testAnItemIsGoneOnceRemoved() throws {
        let box = try box()
        box.add(text: "eins", now: at(1))
        box.add(text: "zwei", now: at(2))
        let first = try XCTUnwrap(box.items().first)
        box.remove(first)
        XCTAssertEqual(box.items().map(\.content), [.text("zwei")])
    }

    func testOnlyTheNewestItemsAreKept() throws {
        let box = try box()
        for number in 0..<(ShareInbox.maxItems + 5) { box.add(text: "t\(number)", now: at(Double(number))) }
        let items = box.items()
        XCTAssertEqual(items.count, ShareInbox.maxItems)
        XCTAssertEqual(items.first?.content, .text("t5"))
        XCTAssertEqual(items.last?.content, .text("t\(ShareInbox.maxItems + 4)"))
    }

    func testWithoutTheSharedFolderNothingHappensAndNothingCrashes() {
        let box = ShareInbox(directory: nil)
        XCTAssertFalse(box.add(text: "x"))
        XCTAssertFalse(box.add(photo: Data([1])))
        XCTAssertTrue(box.items().isEmpty)
    }

    func testStrangeFilesInTheFolderAreIgnored() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let folder = url.appendingPathComponent(ShareInbox.folderName)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        try Data([0xFF, 0xFE]).write(to: folder.appendingPathComponent("a.txt"))
        try Data([1]).write(to: folder.appendingPathComponent("b.dat"))
        XCTAssertTrue(ShareInbox(directory: url).items().isEmpty)
    }

    // MARK: The app reads it

    func testASharedTextAndPhotoBecomeSuggestionsAndAreForgotten() async throws {
        let box = try box()
        box.add(text: "Freitag Sporttag", now: at(1))
        box.add(photo: Data([1, 2]), now: at(2))
        let source = DemoDataSource()
        let inbox = InboxViewModel(source: source)
        await inbox.processShared(box)
        let texts = await source.submittedTexts
        let photos = await source.submittedPhotos
        XCTAssertEqual(texts, ["Freitag Sporttag"])
        XCTAssertEqual(photos, [Data([1, 2])])
        XCTAssertTrue(box.items().isEmpty)
    }

    func testWhenTheServerCannotBeReachedTheItemsStayForNextTime() async throws {
        let box = try box()
        box.add(text: "eins", now: at(1))
        box.add(text: "zwei", now: at(2))
        let source = DemoDataSource()
        await source.setTextOutcome(.fails)
        await InboxViewModel(source: source).processShared(box)
        XCTAssertEqual(box.items().count, 2)
        let texts = await source.submittedTexts
        XCTAssertEqual(texts.count, 1, "stops at the first failure instead of trying everything again")
    }

    func testAnItemWithNothingToDoIsForgottenToo() async throws {
        let box = try box()
        box.add(text: "Danke und liebe Grüße")
        let source = DemoDataSource()
        await source.setTextOutcome(.nothingToDo)
        await InboxViewModel(source: source).processShared(box)
        XCTAssertTrue(box.items().isEmpty)
    }

    func testNothingSharedMeansNothingSent() async throws {
        let source = DemoDataSource()
        await InboxViewModel(source: source).processShared(try box())
        let texts = await source.submittedTexts
        let photos = await source.submittedPhotos
        XCTAssertTrue(texts.isEmpty)
        XCTAssertTrue(photos.isEmpty)
    }
}
