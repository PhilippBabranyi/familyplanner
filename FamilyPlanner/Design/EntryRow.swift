import SwiftUI

/// How a line for something of the day looks.
struct EntryLook: Equatable {
    var title: String
    var detail: String?
    var time: TimeOfDay?
    /// Stands in the place of the time, for what counts all day long.
    var symbol: String?
    var person: String?
    /// How much of it ("500 g"), for an entry of a list.
    var amount: String?
    /// Said first in the second line, in red: it is late.
    var alert: String?
    /// False if the line is about nobody: nil as a person means the whole family.
    var showsPerson = true
    var ringsAlarm = false
    /// The circle is filled.
    var isTicked = false
    /// Its time has passed.
    var isFaded = false
    /// Does not take place.
    var isCrossedOut = false
    /// Long texts go on in the next line instead of being cut off.
    var wraps = false
    /// Nothing stands in front of the title, not even free room (a task that nobody has yet).
    var startsAtEdge = false
}

extension EntryLook {
    init(_ entry: DayEntry) {
        var showsPerson = true
        if case .way = entry.kind { showsPerson = entry.person != nil }
        self.init(
            title: entry.title, detail: entry.detail, time: entry.time, person: entry.person,
            showsPerson: showsPerson, ringsAlarm: entry.ringsAlarm, isTicked: entry.isDone, isFaded: entry.isOver,
            isCrossedOut: entry.isCancelled
        )
    }
}

/// One line for something of the day, the same everywhere: an appointment has its time on the left, a task a circle
/// that ticks it off. A tap on the line opens it, the picture on the right says who it is for.
struct EntryRow<Accessory: View>: View {
    let look: EntryLook
    /// Ends the identifiers "entry-…" and "tick-…".
    let identifier: String
    /// Ticks the entry off. Nil for an appointment: it has no circle.
    var tick: (() -> Void)?
    let open: () -> Void
    /// A button of its own at the end of the line ("Wer holt ab?").
    @ViewBuilder let accessory: Accessory

    var body: some View {
        HStack(spacing: 0) {
            if let tick { circle(tick) }
            Button(action: open) {
                HStack(spacing: 0) {
                    if tick == nil, !look.startsAtEdge { leading }
                    texts
                    if let amount = look.amount {
                        Text(amount)
                            .font(.app(.detail))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                            .padding(.trailing, look.showsPerson ? 8 : 0)
                    }
                    if look.showsPerson { AssigneeBadge(assignee: look.person) }
                }
                .frame(minHeight: EntryRowSize.height)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(spokenText)
            .accessibilityIdentifier("entry-\(identifier)")
            accessory
        }
        .opacity(look.isFaded || look.isCrossedOut ? 0.55 : 1)
    }

    /// The time, or a symbol for the whole day.
    private var leading: some View {
        Group {
            if let symbol = look.symbol {
                Image(systemName: symbol)
            } else {
                Text(look.time?.description ?? "").monospacedDigit()
            }
        }
        .font(.app(.detail, .semibold))
        .foregroundStyle(Theme.muted)
        .frame(width: EntryRowSize.leading, alignment: .leading)
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 6) {
                Text(look.title)
                    .font(.app(.body))
                    .foregroundStyle(look.isTicked ? Theme.muted : Theme.text)
                    .strikethrough(look.isTicked || look.isCrossedOut)
                if look.ringsAlarm { AlarmBadge() }
            }
            if let second = secondLine {
                second
                    .font(.app(.small))
                    .foregroundStyle(Theme.muted)
            }
        }
        .lineLimit(look.wraps ? 3 : 1)
        .multilineTextAlignment(.leading)
        .padding(.vertical, look.wraps ? 6 : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing, 8)
    }

    /// What is late in red, then the rest.
    private var secondLine: Text? {
        let detail = look.detail.map { Text($0) }
        guard let alert = look.alert else { return detail }
        let late: Text = Text(alert).fontWeight(.semibold).foregroundStyle(Theme.badge)
        return detail.map { Text("\(late) · \($0)") } ?? late
    }

    private func circle(_ tick: @escaping () -> Void) -> some View {
        Button(action: tick) {
            Image(systemName: look.isTicked ? "checkmark.circle.fill" : "circle")
                .font(.app(.sign))
                .foregroundStyle(look.isTicked ? Theme.accent : Theme.seed)
                .frame(width: EntryRowSize.leading, height: EntryRowSize.height, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(look.isTicked
            ? tr("\(look.title) wieder öffnen", "\(look.title) reopen")
            : tr("\(look.title) abhaken", "\(look.title) tick off"))
        .accessibilityIdentifier("tick-\(identifier)")
    }

    private var spokenText: String {
        let person = look.showsPerson ? look.person : nil
        let parts: [String?] = [
            look.time.map { tr("\($0) Uhr", "\($0)") }, look.title, look.amount, look.alert, look.detail, person
        ]
        return parts.compactMap { $0 }.joined(separator: ", ")
    }
}

extension EntryRow where Accessory == EmptyView {
    init(look: EntryLook, identifier: String, tick: (() -> Void)? = nil, open: @escaping () -> Void) {
        self.init(look: look, identifier: identifier, tick: tick, open: open) { EmptyView() }
    }
}

enum EntryRowSize {
    /// Room for the time or the circle.
    static let leading: CGFloat = 52
    static let height: CGFloat = 50
}
