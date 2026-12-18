import XCTest
@testable import FamilyPlanner

/// "The app was updated but I forgot the SQL step: the message says so instead of only 'could not be loaded'."
@MainActor
final class MissingMigrationTests: XCTestCase {
    private struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    func testAMissingTableIsNamed() {
        let text = "PostgrestError(code: PGRST205, message: Could not find the table 'public.custom_lists' in the cache)"
        XCTAssertEqual(MissingMigration.detect(in: text), "Tabelle custom_lists")
    }

    func testAMissingColumnIsNamed() {
        let schema = "Could not find the 'note' column of 'tasks' in the schema cache"
        XCTAssertEqual(MissingMigration.detect(in: schema), "Spalte note in tasks")
        XCTAssertEqual(MissingMigration.detect(in: "column tasks.note does not exist"), "Spalte tasks.note")
    }

    func testThePostgresWordingIsRecognisedToo() {
        XCTAssertEqual(MissingMigration.detect(in: "relation \"public.absences\" does not exist"), "Tabelle absences")
    }

    func testTheCodeAloneIsEnough() {
        XCTAssertEqual(MissingMigration.detect(in: "code: 42P01"), "Tabelle oder Spalte")
    }

    func testOtherErrorsAreNotMistakenForAMissingStep() {
        XCTAssertNil(MissingMigration.detect(in: "The Internet connection appears to be offline."))
        XCTAssertNil(MissingMigration.detect(in: "new row violates row-level security policy for table \"tasks\""))
        XCTAssertNil(MissingMigration.detect(in: ""))
    }

    func testTheMessageKeepsTheOriginalSentenceAndAddsTheHint() {
        let error = Failure(description: "Could not find the table 'public.custom_lists' in the schema cache")
        XCTAssertEqual(
            MissingMigration.message("Die Listen konnten nicht geladen werden.", error: error),
            "Die Listen konnten nicht geladen werden. In Supabase fehlt ein SQL-Schritt (Tabelle custom_lists)."
        )
        let base = "Die Listen konnten nicht geladen werden."
        XCTAssertEqual(MissingMigration.message(base, error: Failure(description: "offline")), base)
    }

    func testTheListsScreenShowsTheHintWhenTheTableIsMissing() async {
        let model = ListsViewModel(source: MissingTableSource())
        await model.load()
        XCTAssertEqual(
            model.errorMessage,
            "Die Listen konnten nicht geladen werden. In Supabase fehlt ein SQL-Schritt (Tabelle custom_lists)."
        )
    }
}

private struct MissingTable: Error, CustomStringConvertible {
    var description: String { "Could not find the table 'public.custom_lists' in the schema cache" }
}

private actor MissingTableSource: FamilyDataSource {
    func loadLists() async throws -> [CustomList] { throw MissingTable() }
}
