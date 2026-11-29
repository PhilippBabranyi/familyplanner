import Foundation

/// Public connection details for the Supabase project.
///
/// The URL and the publishable key are public by design and safe to commit. Access control relies on
/// row-level security in the database (see supabase/migrations), never on hiding these values.
/// The secret / service_role key must never appear in this repository.
enum AppConfig {
    static let supabaseURL = URL(string: "https://nnqieyhfnmcfyicgdpsp.supabase.co")!
    /// Crash reports go here. A DSN only allows sending reports, not reading them, so it is public by design.
    static let sentryDSN = "https://54ad591385a8481c1aeb8a5cc5ebb30c@o4512517100470272"
        + ".ingest.de.sentry.io/4512517114495056"
    static let supabasePublishableKey = "sb_publishable_QpWjLh_qOs1Z8sjHuqY-nQ_0lIKIN5N"
}
