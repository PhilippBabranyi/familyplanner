import XCTest
@testable import FamilyPlanner

/// The list on "Anlässe" with many entries: search by name and the two orders.
final class OccasionListTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    private var today: Date { WeekBuilder.date(fromISO: "2026-12-28", calendar: calendar)! }

    private func occasion(_ name: String, _ month: Int, _ day: Int) -> Occasion {
        Occasion(
            id: name + "\(month)-\(day)", name: name, kind: .birthday, month: month, day: day, year: nil, remindDays: 7
        )
    }

    private var all: [Occasion] {
        [
            occasion("Zoe Test", 1, 5), occasion("Anna Test", 12, 30), occasion("Jörg Muster", 3, 1),
            occasion("Anneliese Test", 12, 28), occasion("Clara Beispiel", 11, 2)
        ]
    }

    private func names(_ query: String = "", _ order: OccasionOrder = .nextFirst) -> [String] {
        OccasionPlan.visible(all, matching: query, order: order, from: today).map(\.name)
    }

    func testTheNextOneComesFirstAndPassedOnesGoToTheEnd() {
        XCTAssertEqual(names(), ["Anneliese Test", "Anna Test", "Zoe Test", "Jörg Muster", "Clara Beispiel"])
    }

    func testAToZSortsByNameIgnoringCase() {
        XCTAssertEqual(
            names("", .alphabetical), ["Anna Test", "Anneliese Test", "Clara Beispiel", "Jörg Muster", "Zoe Test"]
        )
    }

    func testTheSameNameInAToZGoesByTheNextDay() {
        let twins = [occasion("Max Test", 6, 1), occasion("Max Test", 1, 1)]
        let sorted = OccasionPlan.visible(twins, matching: "", order: .alphabetical, from: today)
        XCTAssertEqual(sorted.map(\.month), [1, 6])
    }

    func testTheSearchFindsPartsOfANameInAnyCaseAndKeepsTheOrder() {
        XCTAssertEqual(names("ANN"), ["Anneliese Test", "Anna Test"])
        XCTAssertEqual(names("ann", .alphabetical), ["Anna Test", "Anneliese Test"])
    }

    func testTheSearchIgnoresAccents() {
        XCTAssertEqual(names("jorg"), ["Jörg Muster"])
    }

    func testSeveralSearchWordsMustAllMatch() {
        XCTAssertEqual(names("test anna"), ["Anna Test"])
        XCTAssertTrue(names("anna muster").isEmpty)
    }

    func testEmptyOrBlankSearchShowsEverything() {
        XCTAssertEqual(names("").count, 5)
        XCTAssertEqual(names("   ").count, 5)
    }

    func testNoMatchGivesAnEmptyList() {
        XCTAssertTrue(names("xyz").isEmpty)
    }

    @MainActor
    func testTheModelUsesTheSameFilter() async {
        let model = OccasionsModel(source: DemoDataSource())
        await model.load()
        XCTAssertEqual(model.visible(matching: "oma", order: .nextFirst).map(\.name), ["Oma Test"])
        XCTAssertEqual(model.visible(matching: "", order: .alphabetical).map(\.name).first, "Anna Test")
    }

    func testBothOrdersHaveATitle() {
        XCTAssertEqual(OccasionOrder.allCases.map(\.title), ["Nächste zuerst", "A bis Z"])
    }
}
