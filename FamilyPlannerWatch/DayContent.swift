import SwiftUI

/// One day as cards: holiday, pickup, entries, cash. Tasks can be ticked off on today's day.
struct DayContent: View {
    let snapshot: TodaySnapshot
    let store: WatchStore?
    let canTick: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(snapshot.dayTitle)
                .font(WatchTheme.display(18))
                .foregroundStyle(WatchTheme.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let holiday = snapshot.holiday {
                Text("Ferien: \(holiday)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WatchTheme.background)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(WatchTheme.accent, in: Capsule())
            }
            if let pickup = snapshot.pickup {
                pickupCard(pickup, open: snapshot.pickupOpen == true)
            }
            ForEach(snapshot.entries) { entry in
                entryCard(entry)
            }
            if let cash = snapshot.cash {
                Label(cash, systemImage: "eurosign.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WatchTheme.text)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(WatchTheme.butter, in: Capsule())
            }
            if snapshot.entries.isEmpty && snapshot.pickup == nil && snapshot.holiday == nil {
                Text("Heute ist nichts geplant.").font(.footnote).foregroundStyle(WatchTheme.muted)
            }
            if canTick && snapshot.isStale(at: Date()) {
                let time = snapshot.madeAt.formatted(date: .omitted, time: .shortened)
                Text("Stand von \(time). Öffne die App auf dem iPhone.")
                    .font(.system(size: 11)).foregroundStyle(WatchTheme.muted)
            }
        }
    }

    /// Red when nobody is entered to do the pickup, like on the phone.
    private func pickupCard(_ text: String, open: Bool) -> some View {
        Label(text, systemImage: open ? "exclamationmark.triangle.fill" : "car.fill")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(open ? WatchTheme.pickupOpen : WatchTheme.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(open ? WatchTheme.pickupFill : WatchTheme.sageLight,
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    @ViewBuilder
    private func entryCard(_ entry: TodaySnapshot.Entry) -> some View {
        if canTick, let store, let taskId = entry.taskId, !entry.isDone {
            Button { store.complete(taskId: taskId) } label: { content(entry) }.buttonStyle(.plain)
        } else {
            content(entry)
        }
    }

    private func content(_ entry: TodaySnapshot.Entry) -> some View {
        HStack(spacing: 8) {
            Capsule()
                .fill(entry.colorIndex.map { Color(hex: PersonColors.hexes[$0 % PersonColors.hexes.count]) }
                      ?? WatchTheme.muted)
                .frame(width: 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(WatchTheme.text)
                    .strikethrough(entry.isDone)
                    .opacity(entry.isDone ? 0.5 : 1)
                Text(detail(entry)).font(.system(size: 11)).foregroundStyle(WatchTheme.muted)
            }
            Spacer(minLength: 0)
            if entry.isTask {
                Image(systemName: entry.isDone ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(entry.isDone ? WatchTheme.accent : WatchTheme.muted)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(WatchTheme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(WatchTheme.cardEdge))
    }

    private func detail(_ entry: TodaySnapshot.Entry) -> String {
        [entry.time, entry.who, entry.isTask ? "Aufgabe" : nil].compactMap { $0 }.joined(separator: " · ")
    }
}
