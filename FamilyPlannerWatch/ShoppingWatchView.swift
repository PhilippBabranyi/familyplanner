import SwiftUI

/// The card at the end of today that opens the shopping list.
struct ShoppingEntryCard: View {
    let count: Int
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack {
                Label("Einkauf", systemImage: "cart")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(WatchTheme.text)
                Spacer(minLength: 0)
                Text(count == 0 ? "nichts offen" : "\(count) offen")
                    .font(.system(size: 12))
                    .foregroundStyle(WatchTheme.muted)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(WatchTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(WatchTheme.cardEdge))
        }
        .buttonStyle(.plain)
    }
}

/// What is still to buy. A tap puts the item into the basket and it disappears from here.
struct ShoppingWatchView: View {
    let lines: [TodaySnapshot.ShoppingLine]
    let buy: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            DayHeader(small: "Noch zu kaufen", big: "Einkauf")
            if lines.isEmpty {
                Text("Nichts zu kaufen.").font(.footnote).foregroundStyle(WatchTheme.muted).padding(.leading, 4)
            }
            ForEach(lines) { line in
                Button { buy(line.id) } label: { row(line) }.buttonStyle(.plain)
            }
        }
    }

    private func row(_ line: TodaySnapshot.ShoppingLine) -> some View {
        HStack(spacing: 8) {
            Text(line.quantity.isEmpty ? line.name : "\(line.name) · \(line.quantity)")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(WatchTheme.text)
            Spacer(minLength: 0)
            Image(systemName: "circle").foregroundStyle(WatchTheme.muted)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(WatchTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(WatchTheme.cardEdge))
    }
}
