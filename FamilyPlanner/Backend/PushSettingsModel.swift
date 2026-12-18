import Foundation

/// "Mehr > Benachrichtigungen": each person decides which kinds of push they get. A switch answers at once and goes
/// back if saving fails.
@MainActor
final class PushSettingsModel: ObservableObject {
    @Published private(set) var preferences = PushPreferences()
    @Published private(set) var errorMessage: String?
    @Published private(set) var isLoaded = false

    private let source: FamilyDataSource

    init(source: FamilyDataSource) {
        self.source = source
    }

    func load() async {
        do {
            preferences = try await source.loadPushPreferences()
            errorMessage = nil
            isLoaded = true
        } catch {
            errorMessage = "Die Einstellungen konnten nicht geladen werden."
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
            errorMessage = "Das konnte nicht gespeichert werden. Wenn es wieder passiert: Die neue SQL-Datei "
                + "für die Benachrichtigungen muss noch in Supabase ausgeführt werden."
        }
    }
}
