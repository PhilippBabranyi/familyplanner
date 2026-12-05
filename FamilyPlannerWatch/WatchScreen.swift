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
        .containerBackground(WatchTheme.screen, for: .navigation)
    }
}

/// The bar at the bottom: a round button on the left and the green "Neu eintragen" pill. A tap on the pill opens
/// the system input of the watch (dictation, Scribble, keyboard); the text goes to the phone, whose AI makes a
/// suggestion out of it, the same way as for a pasted WhatsApp text.
struct BottomBar: View {
    @ObservedObject var store: WatchStore
    let leading: BarLeading
    @State private var draft = ""
    @State private var sent = false

    var body: some View {
        VStack(spacing: 6) {
            if sent {
                Text("Gesendet. Der Vorschlag liegt gleich in der Glocke auf dem iPhone.")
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
        .padding(.horizontal, 4)
        .padding(.top, 8)
        .padding(.bottom, 0)
        .background(
            LinearGradient(colors: [WatchTheme.background.opacity(0), WatchTheme.background],
                           startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.35))
        )
    }

    @ViewBuilder
    private var leadingButton: some View {
        switch leading {
        case let .week(action): roundButton("Woche", icon: "calendar", action: action)
        case let .home(action): roundButton("Heute", icon: "house.fill", action: action)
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

    private var pill: some View {
        ZStack {
            TextField(text: $draft, prompt: Text("Neu eintragen").foregroundStyle(WatchTheme.background)) {
                Text("Neu eintragen")
            }
            .textFieldStyle(.plain)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(WatchTheme.background)
            .submitLabel(.send)
            .onSubmit(send)
            .padding(.leading, 28)
            .padding(.trailing, 26)
            HStack {
                Image(systemName: "pencil").font(.system(size: 12, weight: .semibold))
                Spacer()
                Image(systemName: "mic.fill").font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(WatchTheme.background)
            .padding(.horizontal, 11)
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36)
        .background(WatchTheme.accent, in: Capsule())
        .contentShape(Capsule())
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
