import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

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
                Label(holiday, systemImage: "sun.max.fill").foregroundStyle(.yellow)
            }
            if let pickup = snapshot.pickup {
                pickupRow(pickup, open: snapshot.pickupOpen == true)
            }
            ForEach(snapshot.entries) { entry in
                row(entry)
            }
            if let cash = snapshot.cash {
                Label(cash, systemImage: "eurosign.circle.fill").foregroundStyle(.green)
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

    /// Red when nobody is entered to do the pickup, like on the phone.
    private func pickupRow(_ text: String, open: Bool) -> some View {
        Label(text, systemImage: open ? "exclamationmark.triangle.fill" : "car.fill")
            .foregroundStyle(open ? .red : .orange)
    }

    @ViewBuilder
    private func row(_ entry: TodaySnapshot.Entry) -> some View {
        if let taskId = entry.taskId, !entry.isDone {
            Button { store.complete(taskId: taskId) } label: { content(entry) }
        } else {
            content(entry)
        }
    }

    private func content(_ entry: TodaySnapshot.Entry) -> some View {
        HStack(spacing: 8) {
            Capsule()
                .fill(entry.colorIndex.map { Color(hex: PersonColors.hexes[$0 % PersonColors.hexes.count]) } ?? .gray)
                .frame(width: 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title).strikethrough(entry.isDone).opacity(entry.isDone ? 0.5 : 1)
                Text(detail(entry)).font(.caption2).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: icon(entry)).foregroundStyle(entry.isDone ? .green : .secondary)
        }
    }

    private func icon(_ entry: TodaySnapshot.Entry) -> String {
        if !entry.isTask { return "calendar" }
        return entry.isDone ? "checkmark.circle.fill" : "circle"
    }

    private func detail(_ entry: TodaySnapshot.Entry) -> String {
        [entry.time, entry.who, entry.isTask ? "Aufgabe" : nil].compactMap { $0 }.joined(separator: " · ")
    }
}
