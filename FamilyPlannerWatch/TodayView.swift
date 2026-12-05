import SwiftUI

/// Today, then a button for the week and a field to dictate something new.
struct TodayView: View {
    @ObservedObject var store: WatchStore

    var body: some View {
        NavigationStack {
            if let snapshot = store.snapshot {
                ScrollView {
                    VStack(spacing: 8) {
                        DayContent(snapshot: snapshot, store: store, canTick: true)
                        if let days = snapshot.days, !days.isEmpty {
                            NavigationLink {
                                WeekOverview(days: days)
                            } label: {
                                Label("Woche", systemImage: "calendar")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(WatchTheme.text)
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                    .background(WatchTheme.card, in: Capsule())
                                    .overlay(Capsule().stroke(WatchTheme.cardEdge))
                            }
                            .buttonStyle(.plain)
                        }
                        DictationField(store: store)
                    }
                }
                .containerBackground(WatchTheme.background, for: .navigation)
            } else {
                Text("Öffne den Familienplaner auf dem iPhone, dann erscheint hier der Tag.")
                    .font(.footnote)
                    .foregroundStyle(WatchTheme.muted)
                    .multilineTextAlignment(.center)
                    .padding()
                    .containerBackground(WatchTheme.background, for: .navigation)
            }
        }
    }
}

/// The week: one row per following day; a tap shows the day.
struct WeekOverview: View {
    let days: [TodaySnapshot]

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Text("Woche")
                    .font(WatchTheme.display(18))
                    .foregroundStyle(WatchTheme.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(days, id: \.dayTitle) { day in
                    NavigationLink {
                        ScrollView { DayContent(snapshot: day, store: nil, canTick: false) }
                            .containerBackground(WatchTheme.background, for: .navigation)
                    } label: {
                        row(day)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .containerBackground(WatchTheme.background, for: .navigation)
    }

    private func row(_ day: TodaySnapshot) -> some View {
        HStack(spacing: 10) {
            Text(day.listTitle)
                .font(WatchTheme.display(16))
                .foregroundStyle(WatchTheme.text)
            Spacer(minLength: 0)
            Text(day.overview)
                .font(.system(size: 12))
                .foregroundStyle(day.pickupOpen == true ? WatchTheme.pickupOpen : WatchTheme.muted)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(WatchTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(WatchTheme.cardEdge))
    }
}

/// "Sprechen …": the watch's own dictation. The phone lets the AI read it and puts a suggestion into the bell.
struct DictationField: View {
    @ObservedObject var store: WatchStore
    @State private var draft = ""
    @State private var sent = false

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "square.and.pencil").foregroundStyle(WatchTheme.accent)
                TextField("Neues eintragen", text: $draft)
                    .submitLabel(.send)
                    .onSubmit(send)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 40)
            .background(WatchTheme.sageLight, in: Capsule())
            if sent {
                Text("Gesendet. Der Vorschlag wartet in der Glocke auf dem iPhone.")
                    .font(.system(size: 11))
                    .foregroundStyle(WatchTheme.muted)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        draft = ""
        guard !text.isEmpty else { return }
        store.suggest(text: text)
        sent = true
        Task {
            try? await Task.sleep(for: .seconds(6))
            sent = false
        }
    }
}
