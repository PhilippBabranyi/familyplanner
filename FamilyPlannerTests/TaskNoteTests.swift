import XCTest
@testable import FamilyPlanner

/// "I can put a note on a task, like on an appointment: 'bring the form'. It is shown on the task, I can change
/// it, and it is part of the backup."
@MainActor
final class TaskNoteTests: XCTestCase {
    private func draft(_ title: String, note: String = "") -> TaskDraft {
        TaskDraft(id: nil, title: title, assigneeId: nil, dueOn: nil, cashCents: nil, note: note)
    }

    func testANoteIsSavedWithANewTaskAndShownOnIt() async throws {
        let model = TasksViewModel(source: DemoDataSource())
        _ = await model.save(draft("Sign form", note: "Bring a pen"))
        await model.load()
        let task = try XCTUnwrap(model.board.tasks.first { $0.title == "Sign form" })
        XCTAssertEqual(task.note, "Bring a pen")
    }

    func testTheNoteOfAnExistingTaskCanBeChangedAndRemoved() async throws {
        let model = TasksViewModel(source: DemoDataSource())
        await model.load()
        let existing = try XCTUnwrap(model.board.tasks.first)
        var edit = existing.restoreDraft
        edit.id = existing.id
        edit.note = "Ask Grandma first"
        _ = await model.save(edit)
        await model.load()
        XCTAssertEqual(model.board.tasks.first { $0.id == existing.id }?.note, "Ask Grandma first")
        edit.note = ""
        _ = await model.save(edit)
        await model.load()
        XCTAssertEqual(model.board.tasks.first { $0.id == existing.id }?.note, "", "an emptied note is really gone")
    }

    func testANoteSurvivesDeletingAndRestoringTheTask() async throws {
        let model = TasksViewModel(source: DemoDataSource())
        _ = await model.save(draft("Sign form", note: "Bring a pen"))
        await model.load()
        let task = try XCTUnwrap(model.board.tasks.first { $0.title == "Sign form" })
        XCTAssertEqual(task.restoreDraft.note, "Bring a pen", "undoing a delete brings the note back too")
    }

    func testATaskWithoutANoteHasNone() async {
        let model = TasksViewModel(source: DemoDataSource())
        await model.load()
        XCTAssertTrue(model.board.tasks.allSatisfy { $0.note.isEmpty })
    }

    func testTheNoteIsPartOfTheBackup() async throws {
        let source = DemoDataSource()
        try await source.saveTask(draft("Sign form", note: "Bring a pen"))
        let data = try await FamilyBackup.make(from: source, now: Date())
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let tasks = file["tasks"] as? [[String: Any]] ?? []
        XCTAssertEqual(tasks.first { $0["title"] as? String == "Sign form" }?["note"] as? String, "Bring a pen")
        XCTAssertNil(tasks.first { $0["title"] as? String == "Zahnarzt-Termin ausmachen" }?["note"])
    }

    func testTheNoteIsOnlyWrittenWhenTheDatabaseHasTheColumn() throws {
        let with = TaskWrite(
            familyId: nil, title: "T", assignee: nil, assigneePerson: nil, dueOn: nil, dueTime: nil,
            cashCents: nil, note: "x"
        )
        let without = TaskWrite(
            familyId: nil, title: "T", assignee: nil, assigneePerson: nil, dueOn: nil, dueTime: nil, cashCents: nil
        )
        let withJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(with)) as? [String: Any])
        let withoutJSON = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(without)) as? [String: Any]
        )
        XCTAssertEqual(withJSON["note"] as? String, "x")
        XCTAssertNil(withoutJSON["note"], "without the column the request must not mention it")
    }

    func testRowsWithoutANoteColumnStillReadAsTasksWithoutNote() throws {
        let json = """
        {"id":"00000000-0000-0000-0000-00000000c001","title":"Old","assignee":null,"assignee_person":null,
         "due_on":null,"due_time":null,"status":"open","cash_cents":null,"series_id":null,"alarm_minutes":null,
         "done_at":null,"archived_at":null}
        """
        let row = try JSONDecoder().decode(TaskRow.self, from: Data(json.utf8))
        XCTAssertEqual(row.makeItem(names: PeopleNames()).note, "")
    }

    func testANoteIsCleanedBeforeSaving() {
        XCTAssertEqual(TaskDraft.cleanedNote("  Bring a pen \n"), "Bring a pen")
        XCTAssertEqual(TaskDraft.cleanedNote(" \n "), "", "only blanks means no note")
        XCTAssertEqual(TaskDraft.cleanedNote(String(repeating: "x", count: 600)).count, 500,
                       "a long note is cut to what the database accepts instead of failing to save")
        XCTAssertEqual(TaskDraft.cleanedNote(String(repeating: "x", count: 500)).count, 500)
    }

    func testAFailedSaveOfANoteIsReported() async throws {
        let model = TasksViewModel(source: ReadOnlySource())
        let task = TaskItem(id: "t1", title: "Form", due: "ohne Datum", status: .open, note: "Old note")
        var edit = task.restoreDraft
        edit.id = task.id
        edit.note = "New note"
        let saved = await model.save(edit)
        XCTAssertFalse(saved)
        XCTAssertNotNil(model.errorMessage, "the user is told that the note was not saved")
    }
}
