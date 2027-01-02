import SwiftUI

/// The bell's list: what the mails suggest. Each card can be accepted (opens the filled form),
/// dismissed, or the mail can be opened.
struct SuggestionsSheet: View {
    @ObservedObject var inbox: InboxViewModel
    @ObservedObject var tasks: TasksViewModel
    @ObservedObject var week: WeekViewModel

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var accepting: InboxSuggestion?
    @State private var members: [Member] = []
    /// Why the last cancellation or new time could not be carried out.
    @State private var changeError: String?

    var body: some View {
        NavigationStack {
            List {
                VStack(spacing: 14) {
                    if let message = inbox.errorMessage ?? changeError {
                        ErrorBanner(message: message)
                    }
                    ReadMessage(inbox: inbox)
                }
                .listCard(top: 20)
                Group {
                    ForEach(week.openPickups()) { pickup in
                        OpenPickupCard(pickup: pickup, accounts: week.accounts, label: pickup.label) { member in
                            Task {
                                _ = await week.setPickupDriver(
                                    dayText: pickup.dayText, memberId: member.id, child: pickup.child?.id
                                )
                            }
                        }
                    }
                    if inbox.suggestions.isEmpty && week.openPickups().isEmpty {
                        Text(tr("Nichts Neues. Die Mails sind alle erledigt. 🎉",
                                 "Nothing new. All mails are done. 🎉"))
                            .font(.app(.body))
                            .foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: 140)
                            .accessibilityIdentifier("suggestions-empty")
                    }
                }
                .listCard()
                ForEach(inbox.suggestions) { suggestion in
                    SuggestionCard(
                        suggestion: suggestion,
                        accept: { accept(suggestion) },
                        dismiss: { Task { await inbox.decide(suggestion.id, .dismissed) } },
                        openMail: {
                            // Gmail's app cannot open one single mail from a link, so the subject is copied
                            // for the search field there.
                            UIPasteboard.general.string = suggestion.subject
                            if let link = suggestion.link { openURL(link) }
                        }
                    )
                    .listCard()
                }
                listEnd()
            }
            .screenList(spacing: 14)
            .accessibilityIdentifier("screen-suggestions")
            .background(Theme.background)
            .navigationTitle(tr("Neu für euch", "New for you"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Fertig", "Done")) { dismiss() }
                        .accessibilityIdentifier("suggestions-done")
                }
            }
            .refreshable { await inbox.load() }
        }
        .task {
            members = await tasks.members()
            await inbox.load()
        }
        .sheet(item: $accepting) { suggestion in
            acceptForm(for: suggestion)
        }
    }

    /// A new entry opens the filled form; a change to an existing appointment is done with this one tap.
    private func accept(_ suggestion: InboxSuggestion) {
        guard suggestion.kind.changesAnAppointment else {
            accepting = suggestion
            return
        }
        Task {
            changeError = await week.apply(suggestion)
            if changeError == nil { await inbox.decide(suggestion.id, .accepted) }
        }
    }

    @ViewBuilder
    private func acceptForm(for suggestion: InboxSuggestion) -> some View {
        switch suggestion.kind {
        case .cancel, .move:
            EmptyView()
        case .task:
            TaskFormView(
                existing: nil,
                today: week.today,
                members: members,
                prefill: SuggestionDrafts.task(from: suggestion),
                onSave: { draft in
                    let saved = await tasks.save(draft)
                    if saved { await inbox.decide(suggestion.id, .accepted) }
                    return saved
                },
                onDelete: { _ in false }
            )
        case .event:
            CalendarItemFormView(
                existing: nil,
                defaultDate: FormDates.date(fromISO: suggestion.date) ?? Date(),
                today: week.today,
                members: members,
                prefill: SuggestionDrafts.event(from: suggestion),
                onSave: { draft in
                    let saved = await week.save(draft)
                    if saved { await inbox.decide(suggestion.id, .accepted) }
                    return saved
                },
                onDelete: { _ in false }
            )
        }
    }
}

/// How a suggestion fills the forms. Amounts always go into the cash field, in euros.
enum SuggestionDrafts {
    static func task(from suggestion: InboxSuggestion) -> TaskDraft {
        TaskDraft(
            id: nil, title: suggestion.title, assigneeId: nil, dueOn: suggestion.date,
            cashCents: suggestion.amountCentsInEuro,
            dueTime: suggestion.date == nil ? nil : suggestion.time?.description,
            source: suggestion.source
        )
    }

    static func event(from suggestion: InboxSuggestion) -> CalendarItemDraft {
        CalendarItemDraft(
            id: nil, title: suggestion.title, note: "",
            startsOn: suggestion.date ?? FormDates.iso(Date()), time: suggestion.time ?? .at(9, 0),
            weekdays: [], repeatUntil: nil, skipHolidays: false, assigneeId: nil,
            cashCents: suggestion.amountCentsInEuro, source: suggestion.source
        )
    }
}

extension InboxSuggestion.Kind {
    var label: String {
        switch self {
        case .event: tr("Termin", "Appointment")
        case .task: tr("Aufgabe", "Task")
        case .cancel: tr("Absage", "Cancellation")
        case .move: tr("Verschiebung", "Change")
        }
    }

    var symbol: String {
        switch self {
        case .event: "calendar"
        case .task: "checkmark.square"
        case .cancel: "calendar.badge.minus"
        case .move: "calendar.badge.clock"
        }
    }

    var acceptTitle: String {
        switch self {
        case .event, .task: tr("Übernehmen", "Add")
        case .cancel: tr("Fällt aus", "Cancelled")
        case .move: tr("Verschieben", "Move")
        }
    }
}

extension InboxSuggestion {
    /// The chips of the card. A change names the appointment as it is now, and a move also the new day and time.
    var facts: [String] {
        switch kind {
        case .event, .task: [whenText, amountText].compactMap { $0 }
        case .cancel: [target?.whenText].compactMap { $0 }
        case .move: [target.map { tr("Bisher \($0.whenText)", "Was \($0.whenText)") },
                    whenText.map { tr("Neu \($0)", "New \($0)") }].compactMap { $0 }
        }
    }
}

private struct SuggestionCard: View {
    let suggestion: InboxSuggestion
    let accept: () -> Void
    let dismiss: () -> Void
    let openMail: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: suggestion.kind.symbol)
                    .foregroundStyle(Theme.accent)
                Text(suggestion.kind.label)
                    .font(.app(.small, .semibold))
                    .foregroundStyle(Theme.muted)
                Spacer()
            }
            Text(suggestion.title)
                .font(.app(.heading, .semibold))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !facts.isEmpty {
                let row = suggestion.kind == .move
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                    : AnyLayout(HStackLayout(spacing: 8))
                row {
                    ForEach(facts, id: \.self) { fact in
                        Text(fact)
                            .font(.app(.small, .semibold))
                            .foregroundStyle(Theme.text)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 30)
                            .background(Theme.surface, in: Capsule())
                    }
                }
            }
            Text(suggestion.summary)
                .font(.app(.detail))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(tr("Von \(suggestion.sender)", "From \(suggestion.sender)"))
                .font(.app(.small))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
            Text(tr("Betreff: \(suggestion.subject)", "Subject: \(suggestion.subject)"))
                .font(.app(.small))
                .foregroundStyle(Theme.muted)
                .lineLimit(2)
            HStack(spacing: 8) {
                Button(action: accept) {
                    Text(suggestion.kind.acceptTitle)
                        .font(.app(.detail, .semibold))
                        .foregroundStyle(Theme.surface)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background(Theme.accent, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("suggestion-accept-\(suggestion.id)")
                Button(action: dismiss) {
                    Text(tr("Brauche ich nicht", "Don't need it"))
                        .font(.app(.detail, .semibold))
                        .foregroundStyle(Theme.text)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background(Theme.surface, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("suggestion-dismiss-\(suggestion.id)")
                Spacer(minLength: 0)
                if suggestion.link != nil {
                    Button(action: openMail) {
                        Image(systemName: "envelope")
                            .font(.app(.body, .semibold))
                            .foregroundStyle(Theme.accent)
                            .frame(width: 44, height: 44)
                            .background(Theme.surface, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("Betreff kopieren und Gmail öffnen", "Copy subject and open Gmail"))
                    .accessibilityIdentifier("suggestion-mail-\(suggestion.id)")
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Theme.sageLight, in: Theme.card)
    }

    /// Date, time and amount as small chips.
    private var facts: [String] { suggestion.facts }
}
