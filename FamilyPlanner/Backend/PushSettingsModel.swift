import Foundation

/// "Mehr > Benachrichtigungen": each person decides which kinds of push they get. A switch answers at once and goes
/// back if saving fails.
@MainActor
final class PushSettingsModel: ObservableObject {
    @Published private(set) var preferences = PushPreferences()
    @Published private(set) var errorMessage: String?
    @Published private(set) var isLoaded = false
    /// How many days before this person wants the reminder for occasions; nil = as the occasion says.
    @Published private(set) var occasionDays: Int?

    private let source: FamilyDataSource

    init(source: FamilyDataSource) {
        self.source = source
    }

    func load() async {
        do {
            preferences = try await source.loadPushPreferences()
            occasionDays = await source.loadOccasionDays()
            errorMessage = nil
            isLoaded = true
        } catch {
            errorMessage = tr("Die Einstellungen konnten nicht geladen werden.", "The settings could not be loaded.")
        }
    }

    func set(_ kind: PushKind, enabled: Bool) async {
        let previous = preferences
        preferences = preferences.setting(kind, to: enabled)
        do {
            try await source.setPushPreference(kind: kind, enabled: enabled)
            errorMessage = nil
        } catch {
            preferences = previous
            errorMessage = tr("Das konnte nicht gespeichert werden. Wenn es wieder passiert: Die neue SQL-Datei "
                + "für die Benachrichtigungen muss noch in Supabase ausgeführt werden.",
                "That could not be saved. If it happens again: the new SQL file for notifications still "
                + "needs to be run in Supabase.")
        }
    }

    /// The days before for occasions; nil goes back to "as the occasion says". Goes back if saving fails.
    func setOccasionDays(_ days: Int?) async {
        let previous = occasionDays
        occasionDays = days
        do {
            try await source.setOccasionDays(days)
            errorMessage = nil
        } catch {
            occasionDays = previous
            errorMessage = tr("Das konnte nicht gespeichert werden. Wenn es wieder passiert: Die neue SQL-Datei "
                + "für die Anlässe muss noch in Supabase ausgeführt werden.",
                "That could not be saved. If it happens again: the new SQL file for occasions still needs "
                + "to be run in Supabase.")
        }
    }
}
