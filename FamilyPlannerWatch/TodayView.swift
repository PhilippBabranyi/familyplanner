import SwiftUI

struct TodayView: View {
    @ObservedObject var store: WatchStore

    var body: some View {
        NavigationStack {
            if let snapshot = store.snapshot {
                list(snapshot)
            } else {
                Text("Öffne den Familienplaner auf dem iPhone, dann erscheint hier der Tag.")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .padding()
            }
        }
    }

    private func list(_ snapshot: TodaySnapshot) -> some View {
        List {
            if let holiday = snapshot.holiday {
                Label(holiday, systemImage: "sun.max")
            }
            if let pickup = snapshot.pickup {
                Label(pickup, systemImage: "car").foregroundStyle(.orange)
            }
            ForEach(snapshot.entries) { entry in
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.title).strikethrough(entry.isDone)
                    Text(detail(entry)).font(.caption2).foregroundStyle(.secondary)
                }
            }
            if let cash = snapshot.cash {
                Label(cash, systemImage: "eurosign.circle")
            }
            if snapshot.entries.isEmpty && snapshot.pickup == nil && snapshot.holiday == nil {
                Text("Heute ist nichts geplant.").foregroundStyle(.secondary)
            }
            if snapshot.isStale(at: Date()) {
                let time = snapshot.madeAt.formatted(date: .omitted, time: .shortened)
                Text("Stand von \(time). Öffne die App auf dem iPhone.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .navigationTitle(snapshot.dayTitle)
    }

    private func detail(_ entry: TodaySnapshot.Entry) -> String {
        [entry.time, entry.who, entry.isTask ? "Aufgabe" : nil].compactMap { $0 }.joined(separator: " · ")
    }
}
