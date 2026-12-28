import Foundation

// What the demo keeps beside the entries of the calendar: cash at hand, cancelled days, times away.

extension DemoDataSource {
    func setCashReady(sourceId: String, day: String, ready: Bool) async throws {
        let key = "\(sourceId)-\(day)"
        if ready { calendar.cashReady.insert(key) } else { calendar.cashReady.remove(key) }
    }

    func setCancelled(itemId: String, day: String, cancelled: Bool) async throws {
        let key = "\(itemId)-\(day)"
        if cancelled { calendar.cancelled.insert(key) } else { calendar.cancelled.remove(key) }
    }

    func saveAbsence(_ draft: AbsenceDraft) async throws {
        calendar.absences.removeAll { $0.id == draft.id }
        calendar.absences.append(Absence(
            id: draft.id ?? UUID().uuidString, label: draft.label, startsOn: draft.startsOn, endsOn: draft.endsOn,
            people: draft.people
        ))
    }

    func deleteAbsence(id: String) async throws {
        calendar.absences.removeAll { $0.id == id }
    }
}
