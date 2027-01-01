import SwiftUI

/// "Mehr > Familienrat": what waits for a decision, on one page for ten minutes together. Tapping a block leads to
/// the place where it is dealt with.
struct FamilyCouncilView: View {
    let source: FamilyDataSource
    @ObservedObject var week: WeekViewModel
    @ObservedObject var tasks: TasksViewModel
    @ObservedObject var occasions: OccasionsModel
    let open: (Route) -> Void
    @State private var suggestions = 0

    private var council: FamilyCouncil {
        FamilyCouncil.make(
            .init(
                suggestions: suggestions, openWays: week.openWayLines(at: week.currentTime),
                occasions: occasions.occasions
            ),
            board: tasks.board, today: FormDates.iso(week.today), now: week.currentTime
        )
    }

    var body: some View {
        let council = council
        List {
            SubpageHead(title: tr("Familienrat", "Family council")) {
                Text(tr("Zehn Minuten zu zweit: was auf eine Entscheidung wartet.",
                        "Ten minutes together: what is waiting for a decision."))
                    .font(.app(.detail))
                    .foregroundStyle(Theme.muted)
            }
            if council.isEmpty {
                card(EmptyTexts.councilNothing, id: "council-empty")
            }
            if let text = council.decisionsText {
                block(tr("Wartet auf euch", "Waiting for you"), lines: [text], id: "council-decisions")
            }
            if !council.late.isEmpty {
                block(tr("Überfällig", "Overdue"), lines: lateLines(council), id: "council-late", warns: true) {
                    open(.tasks)
                }
            }
            if !council.openWays.isEmpty {
                block(tr("Noch niemand eingetragen", "Nobody set yet"), lines: council.openWays,
                      id: "council-ways", warns: true) {
                    open(.week)
                }
            }
            if !council.occasions.isEmpty {
                block(tr("Anlässe dieser Woche", "Occasions this week"), lines: council.occasions,
                      id: "council-occasions") {
                    open(.occasions)
                }
            }
            listEnd()
        }
        .screenList(spacing: 14)
        .accessibilityIdentifier("screen-council")
        .refreshable { await load() }
        .task { await load() }
    }

    private func lateLines(_ council: FamilyCouncil) -> [String] {
        var lines = council.late.prefix(FamilyCouncil.shownLate).map { task in
            ["\(task.title) (\(task.since))", task.person.map { "– \($0)" }].compactMap { $0 }.joined(separator: " ")
        }
        if council.moreLate > 0 {
            lines.append("… \(tr("und", "and")) \(council.moreLate) \(tr("weitere", "more"))")
        }
        return lines
    }

    private func load() async {
        suggestions = (try? await source.loadSuggestions().count) ?? 0
    }

    private func block(
        _ title: String, lines: [String], id: String, warns: Bool = false, action: (() -> Void)? = nil
    ) -> some View {
        let content = VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.app(.small, .semibold))
                .foregroundStyle(warns ? Theme.pickupOpen : Theme.muted)
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.app(.detail))
                    .foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .padding(14)
        .background(Theme.surface, in: Theme.card)
        .contentShape(Theme.card)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
        return Group {
            if let action {
                Button(action: action) { content }.buttonStyle(.plain)
            } else {
                content
            }
        }
        .listCard()
    }

    private func card(_ text: String, id: String) -> some View {
        Text(text)
            .font(.app(.detail))
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity, minHeight: 70)
            .accessibilityIdentifier(id)
            .listCard()
    }
}
