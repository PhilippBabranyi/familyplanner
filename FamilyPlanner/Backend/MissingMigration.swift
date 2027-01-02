import Foundation

/// Recognises the database's answer "this table or column does not exist": the app was updated, but the SQL step
/// that belongs to it was not run in Supabase yet. Then the message says that, instead of "could not be loaded".
enum MissingMigration {
    /// What is missing, in words ("Tabelle custom_lists"); nil if the error is something else.
    static func detect(in text: String) -> String? {
        let patterns: [(String, ([String]) -> String)] = [
            ("Could not find the table '([^']+)'", { "\(tr("Tabelle", "table")) \(clean($0[0]))" }),
            ("Could not find the '([^']+)' column of '([^']+)'", {
                "\(tr("Spalte", "column")) \($0[0]) in \(clean($0[1]))"
            }),
            ("relation \"([^\"]+)\" does not exist", { "\(tr("Tabelle", "table")) \(clean($0[0]))" }),
            ("column ([A-Za-z0-9_.\"]+) does not exist", {
                "\(tr("Spalte", "column")) \($0[0].replacingOccurrences(of: "\"", with: ""))"
            })
        ]
        let nsText = text as NSString
        for (pattern, describe) in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: nsText.length))
            else { continue }
            let groups = (1..<match.numberOfRanges).map { nsText.substring(with: match.range(at: $0)) }
            return describe(groups)
        }
        // The codes alone, if the words are missing: undefined table, undefined column, not in the schema cache.
        if ["PGRST205", "PGRST204", "42P01", "42703"].contains(where: text.contains) {
            return tr("Tabelle oder Spalte", "table or column")
        }
        return nil
    }

    /// `base`, and if the reason is a missing SQL step, the hint that names it.
    static func message(_ base: String, error: Error) -> String {
        guard let missing = detect(in: String(describing: error)) else { return base }
        return tr(
            "\(base) In Supabase fehlt ein SQL-Schritt (\(missing)).",
            "\(base) A SQL step is missing in Supabase (\(missing))."
        )
    }

    private static func clean(_ name: String) -> String {
        name.replacingOccurrences(of: "public.", with: "")
    }
}
