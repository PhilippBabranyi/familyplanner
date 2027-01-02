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
    /// When the newest mail suggestion came in (they are kept for 30 days); nil if there is none.
    var lastMailAt: Date?
    var now: Date

    /// One sentence above the lines: everything fine, or how many lines need a look.
    static func summary(of lines: [DiagnosisLine]) -> String {
        let warnings = lines.filter { $0.level == .warning }.count
        switch warnings {
        case 0: return tr("Alles in Ordnung", "All good")
        case 1: return tr("1 Punkt prüfen", "1 item to check")
        default: return tr("\(warnings) Punkte prüfen", "\(warnings) items to check")
        }
    }

    var lines: [DiagnosisLine] {
        var result = [
            DiagnosisLine(title: tr("App-Version", "App version"), value: appVersion, level: .neutral),
            DiagnosisLine(title: tr("Letzter Abgleich", "Last sync"),
                          value: relative(lastSync, never: tr("noch nicht", "not yet")),
                          level: lastSync == nil ? .warning : .good),
            pushLine,
            alarmLine,
            mailLine,
        ]
        result.append(contentsOf: digestLines)
        return result
    }

    private var mailLine: DiagnosisLine {
        guard let lastMailAt else {
            return DiagnosisLine(
                title: tr("Letzte Mail eingegangen", "Last mail received"),
                value: tr("In den letzten 30 Tagen keine", "None in the last 30 days"), level: .neutral
            )
        }
        return DiagnosisLine(title: tr("Letzte Mail eingegangen", "Last mail received"),
                             value: relative(lastMailAt, never: ""), level: .good)
    }

    private var pushLine: DiagnosisLine {
        if pushAllowed == false {
            return DiagnosisLine(
                title: "Push",
                value: tr("In den iOS-Einstellungen ausgeschaltet", "Turned off in iOS settings"),
                level: .warning)
        }
        guard let registered = pushRegisteredAt else {
            return DiagnosisLine(
                title: "Push",
                value: tr("Dieses Gerät ist nicht angemeldet", "This device is not registered"),
                level: .warning)
        }
        return DiagnosisLine(
            title: "Push",
            value: tr("Angemeldet \(relative(registered, never: ""))", "Registered \(relative(registered, never: ""))"),
            level: .good)
    }

    private var alarmLine: DiagnosisLine {
        guard let alarm else {
            return DiagnosisLine(
                title: tr("Wecker", "Alarm"),
                value: tr("Braucht iOS 26.1 oder neuer", "Needs iOS 26.1 or newer"),
                level: .warning)
        }
        switch alarm.permission {
        case .denied:
            return DiagnosisLine(
                title: tr("Wecker", "Alarm"),
                value: tr("In den iOS-Einstellungen ausgeschaltet", "Turned off in iOS settings"),
                level: .warning)
        case .notAsked where alarm.count == 0:
            return DiagnosisLine(
                title: tr("Wecker", "Alarm"),
                value: tr("Noch keiner gestellt", "None set yet"),
                level: .neutral)
        default:
            guard alarm.count > 0, let next = alarm.next else {
                return DiagnosisLine(
                    title: tr("Wecker", "Alarm"),
                    value: tr("Erlaubt · keiner gestellt", "Allowed · none set"),
                    level: .neutral)
            }
            return DiagnosisLine(
                title: tr("Wecker", "Alarm"),
                value: tr("Erlaubt · \(alarm.count) gestellt, nächster \(relative(next, never: ""))",
                       "Allowed · \(alarm.count) set, next \(relative(next, never: ""))"),
                level: .good
            )
        }
    }

    private var digestLines: [DiagnosisLine] {
        guard let digest, let lastRun = digest.lastRunAt else {
            return [DiagnosisLine(title: tr("Tägliche Hinweise", "Daily briefing"),
                                  value: tr("Noch kein Lauf bekannt", "No run yet"), level: .warning)]
        }
        let stale = now.timeIntervalSince(lastRun) > Self.digestStaleAfter
        var result = [
            DiagnosisLine(
                title: tr("Letzter Lauf der Hinweise", "Last briefing run"),
                value: relative(lastRun, never: ""),
                          level: stale ? .warning : .good),
            DiagnosisLine(title: tr("Letzte Hinweise gesendet", "Last briefing sent"),
                          value: relative(digest.lastSentAt, never: tr("noch nie", "never")),
                          level: .neutral),
        ]
        if let error = digest.lastError, let errorTime = digest.lastErrorAt {
            result.append(DiagnosisLine(title: tr("Letzter Fehler", "Last error"),
                                        value: "\(relative(errorTime, never: "")): \(error)",
                                        level: .warning))
        }
        return result
    }

    private func relative(_ date: Date?, never: String) -> String {
        guard let date else { return never }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = LanguageManager.shared.language.locale
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: now)
    }
}
