import XCTest
@testable import FamilyPlanner

/// "When I switch the language back and forth, the server hears about it once, with the language I ended on. And
/// push still works if the SQL step for the language has not been run yet."
@MainActor
final class LanguageSyncTests: XCTestCase {
    private let shortWait: UInt64 = 30_000_000
    private let longEnough: UInt64 = 400_000_000

    override func tearDown() {
        LanguageManager.shared.language = .de
        PushState.lastToken = nil
        super.tearDown()
    }

    private func sends(_ sync: LanguageSync, token: String = "abc", changes: [AppLanguage]) async -> [AppLanguage] {
        var sent: [AppLanguage] = []
        for language in changes {
            sync.languageChanged(token: token, language: language) { _, chosen in
                sent.append(chosen)
                return true
            }
        }
        try? await Task.sleep(nanoseconds: longEnough)
        return sent
    }

    func testQuickSwitchingSendsOnlyTheLastChoice() async {
        let sync = LanguageSync(delayNanoseconds: shortWait)
        sync.markSent(token: "abc", language: .de)
        let sent = await sends(sync, changes: [.en, .de, .en])
        XCTAssertEqual(sent, [.en])
    }

    func testSwitchingBackToWhatTheServerHasSendsNothing() async {
        let sync = LanguageSync(delayNanoseconds: shortWait)
        sync.markSent(token: "abc", language: .de)
        let sent = await sends(sync, changes: [.en, .de])
        XCTAssertEqual(sent, [])
    }

    func testTheSameLanguageAgainSendsNothing() async {
        let sync = LanguageSync(delayNanoseconds: shortWait)
        let first = await sends(sync, changes: [.en])
        XCTAssertEqual(first, [.en])
        let again = await sends(sync, changes: [.en])
        XCTAssertEqual(again, [])
    }

    func testAFailedSendIsTriedAgainOnTheNextSwitch() async {
        let sync = LanguageSync(delayNanoseconds: shortWait)
        var attempts = 0
        sync.languageChanged(token: "abc", language: .en) { _, _ in
            attempts += 1
            return false
        }
        try? await Task.sleep(nanoseconds: longEnough)
        sync.languageChanged(token: "abc", language: .en) { _, _ in
            attempts += 1
            return true
        }
        try? await Task.sleep(nanoseconds: longEnough)
        XCTAssertEqual(attempts, 2)
    }

    func testANewPushAddressIsSentEvenWithTheSameLanguage() async {
        let sync = LanguageSync(delayNanoseconds: shortWait)
        sync.markSent(token: "old", language: .en)
        let sent = await sends(sync, token: "new", changes: [.en])
        XCTAssertEqual(sent, [.en])
    }

    func testTheInboxTellsTheServerOnceAboutASwitchAndNothingWithoutAnAddress() async {
        let source = DemoDataSource()
        let inbox = InboxViewModel(source: source, languageDelayNanoseconds: shortWait)
        inbox.languageChanged(.en)
        try? await Task.sleep(nanoseconds: longEnough)
        var devices = await source.registeredDevices
        XCTAssertEqual(devices, [], "no push address yet, nothing to tell")
        await inbox.registerDevice(token: "abc", language: .de)
        inbox.languageChanged(.en)
        inbox.languageChanged(.de)
        inbox.languageChanged(.en)
        try? await Task.sleep(nanoseconds: longEnough)
        devices = await source.registeredDevices
        XCTAssertEqual(devices, [
            RegisteredDevice(token: "abc", language: "de"),
            RegisteredDevice(token: "abc", language: "en")
        ])
    }

    // MARK: Order of SQL step and app build

    private struct Boom: Error {}

    private func failure(_ text: String) -> Error {
        NSError(domain: "x", code: 1, userInfo: [NSLocalizedDescriptionKey: text])
    }

    func testAMissingFunctionIsRecognized() {
        XCTAssertTrue(DeviceRegistration.isMissingFunction(failure("PGRST202: Could not find the function")))
        XCTAssertTrue(DeviceRegistration.isMissingFunction(failure("42883 function does not exist")))
        XCTAssertFalse(DeviceRegistration.isMissingFunction(Boom()))
    }

    func testWithoutTheSQLStepThePhoneIsRegisteredWithoutLanguage() async throws {
        var plain: [String] = []
        try await DeviceRegistration.register(
            token: "abc", language: "en",
            withLanguage: { _, _ in throw self.failure("PGRST202") },
            withoutLanguage: { plain.append($0) }
        )
        XCTAssertEqual(plain, ["abc"])
    }

    func testWithTheSQLStepTheFallbackIsNotUsed() async throws {
        var withLanguage: [String] = []
        var plain: [String] = []
        try await DeviceRegistration.register(
            token: "abc", language: "en",
            withLanguage: { withLanguage.append("\($0)/\($1)") },
            withoutLanguage: { plain.append($0) }
        )
        XCTAssertEqual(withLanguage, ["abc/en"])
        XCTAssertEqual(plain, [])
    }

    func testAnotherErrorIsNotHiddenByTheFallback() async {
        var plain: [String] = []
        do {
            try await DeviceRegistration.register(
                token: "abc", language: "en",
                withLanguage: { _, _ in throw Boom() },
                withoutLanguage: { plain.append($0) }
            )
            XCTFail("the error must come through")
        } catch {
            XCTAssertTrue(error is Boom)
        }
        XCTAssertEqual(plain, [])
    }
}
