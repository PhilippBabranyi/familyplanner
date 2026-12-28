import XCTest
@testable import FamilyPlanner

/// "On Home I see what is next today, at most three things, and I can decide there who picks up."
/// (Design check, package 3.) The demo day is Tuesday, 24 November 2026: nobody is entered for the pickup at 15:20.
@MainActor
final class HomeDayTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    private var today: Date { WeekBuilder.date(fromISO: "2026-11-24", calendar: calendar)! }

    private func loaded(_ source: DemoDataSource = DemoDataSource()) async -> WeekViewModel {
        let model = WeekViewModel(source: source, now: today)
        await model.load()
        return model
    }

    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: today)!
    }

    private let pickup = DayWay(direction: .pickup, day: "2026-11-24")

    private func isWay(_ entry: DayEntry) -> Bool {
        if case .way = entry.kind { return true }
        return false
    }

    private func task(_ title: String, at time: String? = nil) -> TaskDraft {
        TaskDraft(title: title, assigneeId: "Alex", dueOn: "2026-11-24", dueTime: time)
    }

    // MARK: Who picks up?

    func testHomeAsksWhoPicksUpWhileNobodyIsEntered() async {
        let day = await loaded().homeDay(at: at(7))
        XCTAssertEqual(day.questions.map(\.text), ["Wer holt Kim um 15:20 ab?"])
        XCTAssertFalse(day.entries.contains(where: isWay), "an open pickup is a question, not a line as well")
    }

    func testThePersonChosenOnHomeIsEnteredInTheWeek() async throws {
        let model = await loaded()
        let question = try XCTUnwrap(model.homeDay(at: at(7)).questions.first)
        let sam = try XCTUnwrap(model.accounts.first { $0.name == "Sam" })
        let saved = await model.answer(question.way, with: sam)
        XCTAssertTrue(saved)
        XCTAssertEqual(model.driverName(on: .tuesday), "Sam")
        let day = model.homeDay(at: at(7))
        XCTAssertTrue(day.questions.isEmpty, "it is decided, so Home stops asking")
        let way = day.entries.first(where: isWay)
        XCTAssertEqual(way?.title, "Abholung Kim")
        XCTAssertEqual(way?.time, .at(15, 20))
        XCTAssertEqual(way?.person, "Sam")
    }

    func testTheAnswerCountsForTodayAlsoWhileTheWeekShowsAnotherWeek() async throws {
        let model = await loaded()
        model.showWeek(offsetBy: 1)
        let question = try XCTUnwrap(model.homeDay(at: at(7)).questions.first)
        _ = await model.answer(question.way, with: Member(id: "Alex", name: "Alex"))
        XCTAssertNil(model.driverName(on: .tuesday), "next week is still open")
        model.showCurrentWeek()
        XCTAssertEqual(model.driverName(on: .tuesday), "Alex")
    }

    func testHomeAlsoAsksWhoBringsTheChildAndTheEarlierWayFirst() async throws {
        let model = await loaded()
        _ = await model.saveDropoffTimes([.tuesday: .at(8, 30)], remindMinutes: 30)
        let questions = model.homeDay(at: at(7)).questions
        XCTAssertEqual(questions.map(\.text), ["Wer bringt Kim um 08:30 weg?", "Wer holt Kim um 15:20 ab?"])
        _ = await model.answer(try XCTUnwrap(questions.first).way, with: Member(id: "Alex", name: "Alex"))
        XCTAssertEqual(model.dropoffDriverName(on: .tuesday), "Alex")
        XCTAssertEqual(model.homeDay(at: at(7)).questions.map(\.way.direction), [.pickup])
    }

    func testAPersonWhoIsAwayDoesNotCount() async {
        let model = await loaded()
        _ = await model.setPickupDriver(day: .tuesday, memberId: "Alex")
        XCTAssertTrue(model.homeDay(at: at(7)).questions.isEmpty)
        try? await model.source.saveAbsence(
            AbsenceDraft(id: nil, label: "Reise", startsOn: "2026-11-24", endsOn: "2026-11-24", people: ["Alex"])
        )
        await model.load()
        XCTAssertEqual(model.homeDay(at: at(7)).questions.count, 1)
    }

    func testHomeDoesNotAskAnymoreOnceThePickupIsOver() async {
        let model = await loaded()
        XCTAssertEqual(model.homeDay(at: at(15, 20)).questions.count, 1)
        XCTAssertTrue(model.homeDay(at: at(15, 21)).questions.isEmpty)
    }

    func testTheQuestionSaysWhatToTakeAlong() async {
        let model = await loaded()
        _ = await model.setBringNote(day: .tuesday, note: "Buch zurückbringen", child: "KIM")
        XCTAssertEqual(model.homeDay(at: at(7)).questions.first?.bring, "Buch zurückbringen")
    }

    // MARK: What comes next

    func testWhatIsOverLeavesHome() async {
        let model = await loaded()
        XCTAssertEqual(
            model.homeDay(at: at(7)).entries.map(\.title),
            ["Zahnarzt anrufen", "Zutaten fürs Kuchenbacken", "Haushaltshilfe kommt"]
        )
        XCTAssertEqual(model.homeDay(at: at(13, 30)).entries.map(\.title), ["Haushaltshilfe kommt"])
    }

    func testHomeShowsAtMostTheNextThree() async throws {
        let source = DemoDataSource()
        try await source.saveTask(task("Formular abgeben", at: "09:00"))
        let model = await loaded(source)
        let morning = model.homeDay(at: at(7))
        XCTAssertEqual(morning.entries.count, 4)
        XCTAssertEqual(
            morning.next().map(\.title), ["Formular abgeben", "Zahnarzt anrufen", "Zutaten fürs Kuchenbacken"]
        )
        XCTAssertEqual(morning.count, 5, "the seed counts everything, the open pickup included")
    }

    func testATaskWithoutATimeComesAfterWhatHasOne() async throws {
        let source = DemoDataSource()
        try await source.saveTask(task("Karte schreiben"))
        let model = await loaded(source)
        XCTAssertEqual(model.homeDay(at: at(7)).entries.last?.title, "Karte schreiben")
        XCTAssertNil(model.homeDay(at: at(7)).entries.last?.time)
        XCTAssertEqual(model.homeDay(at: at(20)).entries.map(\.title), ["Karte schreiben"], "a task is never over")
    }

    func testATaskTickedOnHomeIsDoneAndLeavesTheDay() async throws {
        let source = DemoDataSource()
        try await source.saveTask(task("Karte schreiben"))
        let model = await loaded(source)
        let tasks = TasksViewModel(source: source)
        tasks.afterChange = { [weak model] in await model?.load() }
        await tasks.load()
        let entry = try XCTUnwrap(model.homeDay(at: at(20)).entries.first)
        guard case let .task(id) = entry.kind else { return XCTFail("a task has a circle") }
        let done = await tasks.markDone(id: id)
        XCTAssertTrue(done)
        XCTAssertEqual(tasks.board.tasks.first { $0.id == id }?.status, .done)
        XCTAssertTrue(model.homeDay(at: at(20)).entries.isEmpty)
        XCTAssertEqual(model.homeDay(at: at(20)).emptyText, "Für heute ist alles erledigt.")
    }

    func testACancelledAppointmentIsNotAhead() async throws {
        let model = await loaded()
        let dentist = try XCTUnwrap(model.plan.items(on: .tuesday).first { $0.title == "Zahnarzt anrufen" })
        _ = await model.setCancelled(dentist, cancelled: true)
        XCTAssertFalse(model.homeDay(at: at(7)).entries.contains { $0.title == "Zahnarzt anrufen" })
    }

    func testAnAppointmentLeadsToItsStoredItem() async throws {
        let model = await loaded()
        let entry = try XCTUnwrap(model.homeDay(at: at(7)).entries.first)
        guard case let .appointment(id) = entry.kind else { return XCTFail("the dentist is an appointment") }
        XCTAssertEqual(model.storedItem(id: id)?.title, "Zahnarzt anrufen")
    }

    // MARK: The second line

    func testTheCashSaysWhetherItIsAtHand() async throws {
        let model = await loaded()
        XCTAssertEqual(model.homeDay(at: at(15)).entries.last?.detail, "40 € bereitlegen")
        let cash = try XCTUnwrap(model.plan.cashEntries.first { $0.title == "Haushaltshilfe kommt" })
        _ = await model.setCashReady(cash, ready: true)
        XCTAssertEqual(model.homeDay(at: at(15)).entries.last?.detail, "40 € liegen bereit")
    }

    func testATaskSaysUntilWhenAndAnAppointmentWhereAndWhat() {
        var form = WeekItem(id: "a", time: .at(9, 0), title: "Formular", taskId: "a")
        XCTAssertEqual(DayEntry(form).detail, "bis 09:00 Uhr")
        form.hasTime = false
        XCTAssertNil(DayEntry(form).detail)
        let swim = WeekItem(id: "b", time: .at(9, 0), title: "Schwimmen", note: "Badekappe", place: "Hallenbad")
        XCTAssertEqual(DayEntry(swim).detail, "Hallenbad · Badekappe")
    }

    // MARK: Nothing ahead

    func testADayWithoutAnythingSaysSo() {
        XCTAssertEqual(HomeDay().emptyText, "Heute steht nichts an.")
        XCTAssertNil(HomeDay(questions: [HomeQuestion(way: pickup, time: .at(15, 20))]).emptyText)
    }

    func testAQuestionWithoutAChildStillReadsWell() {
        XCTAssertEqual(HomeQuestion(way: pickup, time: .at(15, 20)).text, "Wer holt um 15:20 ab?")
    }

    func testTheFullDemoDayIsReallyFull() async {
        // The UI tests rely on it: more than fits, and a question with something to take along.
        let full = DemoFullDay.fill(DemoData.calendarData)
        XCTAssertNotNil(full.pickupNoteOverrides["2026-11-24"])
        XCTAssertGreaterThan(full.items.filter { $0.startsOn == "2026-11-24" }.count, HomeDay.maxEntries)
    }
}
