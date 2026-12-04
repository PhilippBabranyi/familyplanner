import Foundation
import SwiftUI
#if canImport(AlarmKit)
import AlarmKit
#endif

/// What the scheduler needs from the phone's alarm system. The real one is AlarmKit (iOS 26); tests use a fake.
protocol AlarmCenter {
    /// Asks for the permission if it was not asked yet; true if alarms may ring.
    func requestPermission() async -> Bool
    func schedule(id: UUID, title: String, at date: Date) async throws
    func cancel(id: UUID) async
}

/// What the diagnosis page says about alarms.
struct AlarmStatus: Equatable {
    enum Permission: String { case allowed, denied, notAsked }

    var permission: Permission
    /// Alarms that are set and still to come.
    var count: Int
    var next: Date?

    /// True if the person has to switch alarms on in the iOS settings: the phone refused the permission.
    var needsSettingsHint: Bool { permission == .denied }
}

/// Keeps the alarms of this phone in line with the planned list: sets new ones, removes those that are gone or
/// changed, and leaves the rest alone. What was set is remembered in `defaults`, so that nothing is set twice.
final class AlarmScheduler {
    private struct Stored: Codable, Equatable {
        let id: UUID
        let fireAt: Date
        let title: String
    }

    private static let storageKey = "scheduledAlarms"
    private static let permissionKey = "alarmPermission"

    /// Read from what the scheduler saved, so that the diagnosis page needs no access to the alarm system.
    static func status(defaults: UserDefaults = .standard, now: Date = Date()) -> AlarmStatus {
        let saved = defaults.data(forKey: storageKey)
            .flatMap { try? JSONDecoder().decode([String: Stored].self, from: $0) } ?? [:]
        let alarms = saved.values.map(\.fireAt).filter { $0 > now }
        let permission = defaults.string(forKey: permissionKey).flatMap(AlarmStatus.Permission.init) ?? .notAsked
        return AlarmStatus(permission: permission, count: alarms.count, next: alarms.min())
    }

    private let center: AlarmCenter
    private let defaults: UserDefaults

    init(center: AlarmCenter, defaults: UserDefaults = .standard) {
        self.center = center
        self.defaults = defaults
    }

    /// The alarms that are currently set by this app, by key.
    private var stored: [String: Stored] {
        get {
            guard let data = defaults.data(forKey: Self.storageKey),
                  let value = try? JSONDecoder().decode([String: Stored].self, from: data)
            else { return [:] }
            return value
        }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: Self.storageKey) }
    }

    /// The keys of the alarms that are set.
    var scheduledKeys: Set<String> { Set(stored.keys) }

    func sync(_ planned: [PlannedAlarm]) async {
        var current = stored
        let wanted = Dictionary(planned.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        for (key, old) in current where wanted[key].map({ $0.fireAt != old.fireAt || $0.title != old.title }) ?? true {
            await center.cancel(id: old.id)
            current[key] = nil
        }
        let missing = wanted.values.filter { current[$0.key] == nil }
        // Without any alarm to set, the person is not asked for the permission.
        var allowed = false
        if !missing.isEmpty {
            allowed = await center.requestPermission()
            defaults.set((allowed ? AlarmStatus.Permission.allowed : .denied).rawValue, forKey: Self.permissionKey)
        }
        if allowed {
            for alarm in missing.sorted(by: { $0.fireAt < $1.fireAt }) {
                let id = UUID()
                do {
                    try await center.schedule(id: id, title: alarm.title, at: alarm.fireAt)
                    current[alarm.key] = Stored(id: id, fireAt: alarm.fireAt, title: alarm.title)
                } catch {
                    continue
                }
            }
        }
        stored = current
    }
}

/// The alarm system of the phone. Alarms need iOS 26.1; on older systems there is none and nothing is set.
enum SystemAlarmCenter {
    static func make() -> AlarmCenter? {
        #if canImport(AlarmKit)
        if #available(iOS 26.1, *) { return AlarmKitCenter() }
        #endif
        return nil
    }
}

#if canImport(AlarmKit)
/// Marks the alarms of this app. There is nothing to show beyond the title, so there is no extra data.
@available(iOS 26.0, *)
struct FamilyAlarmMetadata: AlarmMetadata {}

@available(iOS 26.1, *)
struct AlarmKitCenter: AlarmCenter {
    func requestPermission() async -> Bool {
        let manager = AlarmManager.shared
        switch manager.authorizationState {
        case .authorized: return true
        case .denied: return false
        default: return (try? await manager.requestAuthorization()) == .authorized
        }
    }

    func schedule(id: UUID, title: String, at date: Date) async throws {
        let alert = AlarmPresentation.Alert(
            title: LocalizedStringResource(stringLiteral: title), secondaryButton: nil, secondaryButtonBehavior: nil
        )
        let attributes = AlarmAttributes<FamilyAlarmMetadata>(
            presentation: AlarmPresentation(alert: alert), metadata: nil, tintColor: Theme.accent
        )
        let configuration = AlarmManager.AlarmConfiguration.alarm(
            schedule: .fixed(date), attributes: attributes, stopIntent: nil, secondaryIntent: nil, sound: .default
        )
        _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
    }

    func cancel(id: UUID) async {
        try? AlarmManager.shared.cancel(id: id)
    }
}
#endif
