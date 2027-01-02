import SwiftUI

/// The card at the end of today that opens the lists.
struct ListsEntryCard: View {
    let openCount: Int
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack {
                Label(tr("Listen", "Lists"), systemImage: "list.bullet")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(WatchTheme.text)
                Spacer(minLength: 0)
                Text(openCount == 0
                     ? tr("nichts offen", "nothing open")
                     : tr("\(openCount) offen", "\(openCount) open"))
                    .font(.system(size: 12))
                    .foregroundStyle(WatchTheme.muted)
            }
            .watchCard()
        }
        .buttonStyle(.plain)
    }
}

/// All lists with the number of open items. A tap opens the list.
struct ListsWatchView: View {
    let lists: [TodaySnapshot.WatchList]
    let open: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            DayHeader(small: tr("Deine", "Your"), big: tr("Listen", "Lists"))
            if lists.isEmpty {
                Text(tr("Noch keine Liste.", "No list yet."))
                    .font(.footnote).foregroundStyle(WatchTheme.muted).padding(.leading, 4)
            }
            ForEach(lists) { list in
                Button { open(list.id) } label: {
                    HStack(spacing: 8) {
                        Image(systemName: list.icon).foregroundStyle(WatchTheme.muted)
                        Text(list.name)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(WatchTheme.text)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Text(list.lines.isEmpty ? "–" : "\(list.lines.count)")
                            .font(.system(size: 12))
                            .foregroundStyle(WatchTheme.muted)
                    }
                    .watchCard()
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// What is still open in one list. A tap ticks the item off and it disappears from here.
struct ListWatchView: View {
    let list: TodaySnapshot.WatchList?
    let tick: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            DayHeader(small: tr("Noch offen", "Still open"), big: list?.name ?? tr("Liste", "List"))
            if list?.lines.isEmpty ?? true {
                Text(tr("Nichts offen.", "Nothing open."))
                    .font(.footnote).foregroundStyle(WatchTheme.muted).padding(.leading, 4)
            }
            ForEach(Array(TodaySnapshot.blocks(of: list?.lines ?? []).enumerated()), id: \.offset) { _, block in
                if let heading = block.heading {
                    Text(heading.uppercased())
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1)
                        .foregroundStyle(WatchTheme.muted)
                        .padding(.leading, 4)
                        .padding(.top, 4)
                }
                ForEach(block.lines) { line in
                    Button { tick(line.id) } label: { row(line) }.buttonStyle(.plain)
                }
            }
        }
    }

    private func row(_ line: TodaySnapshot.ListLine) -> some View {
        HStack(spacing: 8) {
            Text(line.quantity.isEmpty ? line.name : "\(line.name) · \(line.quantity)")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(WatchTheme.text)
            Spacer(minLength: 0)
            Image(systemName: "circle").foregroundStyle(WatchTheme.muted)
        }
        .watchCard()
    }
}

private extension View {
    /// The look of a row on the watch.
    func watchCard() -> some View {
        padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(WatchTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(WatchTheme.cardEdge))
    }
}
