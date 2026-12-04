import Foundation

/// When the daily digest on the server last ran, sent a push and failed. Contains no family data.
struct DigestStatus: Equatable {
    var lastRunAt: Date?
    var lastSentAt: Date?
    var lastErrorAt: Date?
    var lastError: String?
}

/// One line on the diagnosis page.
struct DiagnosisLine: Equatable, Identifiable {
    enum Level: Equatable { case good, warning, neutral }

    let title: String
    let value: String
    let level: Level
    var id: String { title }
}

/// Everything the diagnosis page shows, worked out from plain values so that it can be tested.
struct DiagnosisReport {
    /// The digest runs every few minutes; if it has been silent for longer than this, something is wrong.
    static let digestStaleAfter: TimeInterval = 3600

    var appVersion: String
    var lastSync: Date?
    var pushAllowed: Bool?
    var pushRegisteredAt: Date?
    /// nil: the status could not be loaded (for example before the database was updated).
    var digest: DigestStatus?
    /// nil: this iPhone has no alarms (they need iOS 26.1).
    var alarm: AlarmStatus?
    var now: Date

    var lines: [DiagnosisLine] {
        var result = [
            DiagnosisLine(title: "App-Version", value: appVersion, level: .neutral),
            DiagnosisLine(title: "Letzter Abgleich", value: relative(lastSync, never: "noch nicht"),
                          level: lastSync == nil ? .warning : .good),
            pushLine,
            alarmLine,
        ]
        result.append(contentsOf: digestLines)
        return result
    }

    private var pushLine: DiagnosisLine {
        if pushAllowed == false {
            return DiagnosisLine(title: "Push", value: "In den iOS-Einstellungen ausgeschaltet", level: .warning)
        }
        guard let registered = pushRegisteredAt else {
            return DiagnosisLine(title: "Push", value: "Dieses Gerät ist nicht angemeldet", level: .warning)
        }
        return DiagnosisLine(title: "Push", value: "Angemeldet \(relative(registered, never: ""))", level: .good)
    }

    private var alarmLine: DiagnosisLine {
        guard let alarm else {
            return DiagnosisLine(title: "Wecker", value: "Braucht iOS 26.1 oder neuer", level: .warning)
        }
        switch alarm.permission {
        case .denied:
            return DiagnosisLine(title: "Wecker", value: "In den iOS-Einstellungen ausgeschaltet", level: .warning)
        case .notAsked where alarm.count == 0:
            return DiagnosisLine(title: "Wecker", value: "Noch keiner gestellt", level: .neutral)
        default:
            guard alarm.count > 0, let next = alarm.next else {
                return DiagnosisLine(title: "Wecker", value: "Erlaubt · keiner gestellt", level: .neutral)
            }
            return DiagnosisLine(
                title: "Wecker",
                value: "Erlaubt · \(alarm.count) gestellt, nächster \(relative(next, never: ""))",
                level: .good
            )
        }
    }

    private var digestLines: [DiagnosisLine] {
        guard let digest, let lastRun = digest.lastRunAt else {
            return [DiagnosisLine(title: "Tägliche Hinweise", value: "Noch kein Lauf bekannt", level: .warning)]
        }
        let stale = now.timeIntervalSince(lastRun) > Self.digestStaleAfter
        var result = [
            DiagnosisLine(title: "Letzter Lauf der Hinweise", value: relative(lastRun, never: ""),
                          level: stale ? .warning : .good),
            DiagnosisLine(title: "Letzte Hinweise gesendet", value: relative(digest.lastSentAt, never: "noch nie"),
                          level: .neutral),
        ]
        if let error = digest.lastError, let errorTime = digest.lastErrorAt {
            result.append(DiagnosisLine(title: "Letzter Fehler", value: "\(relative(errorTime, never: "")): \(error)",
                                        level: .warning))
        }
        return result
    }

    private func relative(_ date: Date?, never: String) -> String {
        guard let date else { return never }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: now)
    }
}
