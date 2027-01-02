import SwiftUI

/// What the round button on the left of the bar does: from today to the week, from everywhere else back to today.
enum BarLeading {
    case week(() -> Void)
    case home(() -> Void)
}

/// A screen of the watch: cream background, the content scrolls, the bar stays at the bottom.
struct WatchScreen<Content: View>: View {
    @ObservedObject var store: WatchStore
    let leading: BarLeading
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            content
                .padding(.horizontal, 4)
                .padding(.bottom, 8)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            BottomBar(store: store, leading: leading)
        }
        // The system keeps a free strip at the bottom; without this the bar floated above it.
        .ignoresSafeArea(.container, edges: .bottom)
        .containerBackground(WatchTheme.screen, for: .navigation)
    }
}

/// The bar at the bottom: a round button on the left and the green "Neu eintragen" pill. A tap on the pill opens
/// the system input of the watch (dictation, Scribble, keyboard); the text goes to the phone, whose AI makes a
/// suggestion out of it, the same way as for a pasted WhatsApp text.
struct BottomBar: View {
    @ObservedObject var store: WatchStore
    let leading: BarLeading
    @State private var sent = false

    var body: some View {
        VStack(spacing: 6) {
            if sent {
                Text(tr("Gesendet. Der Vorschlag liegt gleich in der Glocke auf dem iPhone.",
                        "Sent. The suggestion lands in the bell on your iPhone shortly."))
                    .font(.system(size: 12))
                    .foregroundStyle(WatchTheme.text)
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(WatchTheme.sageLight, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            HStack(spacing: 6) {
                leadingButton
                pill
            }
        }
        // Inset from the rounded display corners so neither the round button nor the pill gets clipped.
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .background(
            LinearGradient(colors: [WatchTheme.background.opacity(0), WatchTheme.background],
                           startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.35))
        )
    }

    @ViewBuilder
    private var leadingButton: some View {
        switch leading {
        case let .week(action): roundButton(tr("Woche", "Week"), icon: "calendar", action: action)
        case let .home(action): roundButton(tr("Heute", "Today"), icon: "house.fill", action: action)
        }
    }

    private func roundButton(_ label: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(WatchTheme.text)
                .frame(width: 36, height: 36)
                .background(WatchTheme.card, in: Circle())
                .overlay(Circle().stroke(WatchTheme.cardEdge))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// `TextFieldLink` opens the system input (dictation, Scribble, keyboard) straight from a tap and lets us draw
    /// the button ourselves. A normal `TextField` put a light rectangle on top of the pill.
    private var pill: some View {
        TextFieldLink(prompt: Text(tr("Neu eintragen", "Add new"))) {
            HStack(spacing: 6) {
                Image(systemName: "pencil").font(.system(size: 12, weight: .semibold))
                Text(tr("Neu eintragen", "Add new"))
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                Image(systemName: "mic.fill").font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(WatchTheme.background)
            .padding(.horizontal, 11)
            .frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36)
            .background(WatchTheme.accent, in: Capsule())
        } onSubmit: { text in
            send(text)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }

    private func send(_ typed: String) {
        let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        store.suggest(text: text)
        sent = true
        Task {
            try? await Task.sleep(for: .seconds(6))
            sent = false
        }
    }
}
