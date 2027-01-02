import XCTest
@testable import FamilyPlanner

/// "My phone tells the server which language I use, so the push messages come in that language; when I switch
/// the language in the app, the server is told again."
@MainActor
final class PushLanguageTests: XCTestCase {
    override func tearDown() {
        LanguageManager.shared.language = .de
        PushState.lastToken = nil
        super.tearDown()
    }

    func testTheGermanPhoneRegistersInGerman() async {
        let source = DemoDataSource()
        let inbox = InboxViewModel(source: source)
        await inbox.registerDevice(token: "abc")
        let devices = await source.registeredDevices
        XCTAssertEqual(devices, [RegisteredDevice(token: "abc", language: "de")])
    }

    func testTheEnglishPhoneRegistersInEnglish() async {
        LanguageManager.shared.language = .en
        let source = DemoDataSource()
        let inbox = InboxViewModel(source: source)
        await inbox.registerDevice(token: "abc")
        let devices = await source.registeredDevices
        XCTAssertEqual(devices, [RegisteredDevice(token: "abc", language: "en")])
    }

    func testSwitchingTheLanguageRegistersTheSamePhoneAgain() async {
        let source = DemoDataSource()
        let inbox = InboxViewModel(source: source)
        await inbox.registerDevice(token: "abc", language: .de)
        XCTAssertEqual(PushState.lastToken, "abc", "the address is kept for the switch")
        await inbox.registerDevice(token: PushState.lastToken ?? "", language: .en)
        let devices = await source.registeredDevices
        XCTAssertEqual(devices.map(\.language), ["de", "en"])
        XCTAssertEqual(Set(devices.map(\.token)), ["abc"])
    }

    func testAFailingRegistrationIsNotShownAndRemembersNothingAsRegistered() async {
        let inbox = InboxViewModel(source: FailingSource())
        PushState.registeredAt = Date()
        await inbox.registerDevice(token: "abc", language: .en)
        XCTAssertNil(PushState.registeredAt)
        XCTAssertNil(inbox.errorMessage)
    }
}
