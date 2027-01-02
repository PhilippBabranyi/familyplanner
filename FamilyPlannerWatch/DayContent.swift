import SwiftUI

/// "Samstag" small above, "5. Dezember" big below.
struct DayHeader: View {
    let small: String
    let big: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(small)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(WatchTheme.muted)
            Text(big)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(WatchTheme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 4)
        .padding(.bottom, 4)
    }
}

/// One day as cards: holiday, pickup, entries, cash. Tasks can be ticked off on today's day.
struct DayContent: View {
    let snapshot: TodaySnapshot
    let store: WatchStore?
    let canTick: Bool
    /// When the phone made the snapshot this day comes from; nil on the days of the week.
    let madeAt: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            DayHeader(small: parts.small, big: parts.big)
            if let holiday = snapshot.holiday {
                chip(tr("Ferien: \(holiday)", "Holiday: \(holiday)"), fill: WatchTheme.sage)
            }
            if let away = snapshot.away {
                chip("✈️ \(away)", fill: WatchTheme.butter)
            }
            if let pickup = snapshot.pickup {
                pickupCard(pickup, open: snapshot.pickupOpen == true)
            }
            ForEach(snapshot.entries) { entry in
                entryCard(entry)
            }
            if let cash = snapshot.cash {
                chip(cash, fill: WatchTheme.butter)
            }
            if snapshot.entries.isEmpty && snapshot.pickup == nil && snapshot.holiday == nil && snapshot.away == nil {
                Text(tr("Nichts geplant.", "Nothing planned."))
                    .font(.footnote).foregroundStyle(WatchTheme.muted).padding(.leading, 4)
            }
            if let madeAt, StaleHint.isNeeded(madeAt: madeAt, now: Date()) {
                Text(StaleHint.text(madeAt: madeAt, now: Date()))
                    .font(.system(size: 11)).foregroundStyle(WatchTheme.muted).padding(.leading, 4)
            }
        }
    }

    /// "Samstag, 5. Dezember" split at the comma.
    private var parts: (small: String, big: String) {
        let pieces = snapshot.dayTitle.split(separator: ",", maxSplits: 1).map {
            $0.trimmingCharacters(in: .whitespaces)
        }
        return pieces.count == 2 ? (pieces[0], pieces[1]) : ("", snapshot.dayTitle)
    }

    private func chip(_ text: String, fill: Color) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(WatchTheme.text)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(fill, in: Capsule())
    }

    /// Red when nobody is entered to do the pickup, like on the phone.
    private func pickupCard(_ text: String, open: Bool) -> some View {
        Label(text, systemImage: open ? "exclamationmark.triangle.fill" : "car.fill")
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(open ? WatchTheme.pickupText : WatchTheme.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(open ? WatchTheme.pickupFill : WatchTheme.sageLight,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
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
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(WatchTheme.text)
                    .strikethrough(entry.isDone || entry.cancelled == true)
                    .opacity(entry.isDone || entry.cancelled == true ? 0.5 : 1)
                Text(detail(entry)).font(.system(size: 12)).foregroundStyle(WatchTheme.muted)
                if let note = entry.note {
                    Text(note).font(.system(size: 12)).foregroundStyle(WatchTheme.muted).lineLimit(3)
                }
            }
            Spacer(minLength: 0)
            if entry.isTask {
                Image(systemName: entry.isDone ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(entry.isDone ? WatchTheme.accent : WatchTheme.muted)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(WatchTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(WatchTheme.cardEdge))
        .shadow(color: .black.opacity(0.08), radius: 3, y: 2)
    }

    private func detail(_ entry: TodaySnapshot.Entry) -> String {
        [entry.cancelled == true ? tr("Ausgefallen", "Cancelled") : nil, entry.time, entry.who,
         entry.isTask ? tr("Aufgabe", "Task") : nil]
            .compactMap { $0 }.joined(separator: " · ")
    }
}
