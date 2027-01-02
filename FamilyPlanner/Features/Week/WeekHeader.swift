import SwiftUI

/// The top of the week page, always in view: which week it is, the way to other weeks, and the strip of days.
struct WeekHeader: View {
    @ObservedObject var model: WeekViewModel
    let marks: [DayMark]
    /// The day that is marked: the one that was tapped, or the one the list shows at its top.
    let selected: Weekday
    /// Something that could not be loaded or saved.
    let message: String?
    let pick: (Weekday) -> Void
    /// Shows the week before (-1) or after (1).
    let turn: (Int) -> Void
    let openSheet: (WaySheet) -> Void
    @State private var picksDate = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PageTitle(text: weekTitle) { rareMenu }
            if let message {
                ErrorBanner(message: message)
            }
            if let notice = model.savedNotice {
                NoticeBanner(message: notice)
            }
            weekNavigator
            HStack(spacing: 6) {
                ForEach(marks) { mark in
                    DayButton(mark: mark, isSelected: mark.day == selected) { pick(mark.day) }
                }
            }
        }
        .padding(.horizontal, BottomBar.margin)
        .padding(.bottom, 8)
        .sheet(isPresented: $picksDate) {
            WeekDateSheet(day: model.shownDate(of: selected)) { model.focus(on: $0) }
        }
    }

    private var weekTitle: String {
        switch model.shownWeekOffset {
        case 0: return tr("Diese Woche", "This week")
        case 1: return tr("Nächste Woche", "Next week")
        case -1: return tr("Letzte Woche", "Last week")
        default: return "\(tr("Woche", "Week")) \(model.calendar.component(.weekOfYear, from: model.shownWeekStart))"
        }
    }

    /// The times that are the same every week, and the holidays: they are changed rarely.
    private var rareMenu: some View {
        Menu {
            Button(tr("Abholung und Ferien", "Pickup and holidays"), systemImage: "clock") {
                openSheet(.pickupRules)
            }
            .accessibilityIdentifier("open-pickups")
            Button(tr("Wegbringen", "Drop-off"), systemImage: "figure.walk") { openSheet(.dropoffRules) }
                .accessibilityIdentifier("open-dropoffs")
        } label: {
            RoundIcon(systemName: "ellipsis")
        }
        .accessibilityLabel(tr("Regelzeiten und Ferien", "Regular times and holidays"))
        .accessibilityIdentifier("week-more")
    }

    private var weekNavigator: some View {
        HStack(spacing: 8) {
            Button { picksDate = true } label: {
                HStack(spacing: 4) {
                    Text(WeekRange.text(from: model.shownWeekStart, today: model.today))
                        .font(.app(.detail, .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Image(systemName: "chevron.down").font(.app(.tiny, .bold))
                }
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(tr("Zu einem Datum springen", "Jump to a date"))
            .accessibilityIdentifier("week-jump")
            if !model.isShowingCurrentWeek {
                Button { model.goToToday() } label: {
                    Text(tr("Heute", "Today"))
                        .font(.app(.detail, .semibold))
                        .foregroundStyle(Theme.text)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(Theme.surface, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("week-today")
            }
            Button { turn(-1) } label: { RoundIcon(systemName: "chevron.left") }
                .buttonStyle(.plain)
                .accessibilityLabel(tr("Vorherige Woche", "Previous week"))
                .accessibilityIdentifier("week-previous")
            Button { turn(1) } label: { RoundIcon(systemName: "chevron.right") }
                .buttonStyle(.plain)
                .accessibilityLabel(tr("Nächste Woche", "Next week"))
                .accessibilityIdentifier("week-next")
        }
    }
}

/// A round button of 44 points with a symbol.
struct RoundIcon: View {
    let systemName: String

    var body: some View {
        Image(systemName: systemName)
            .font(.app(.body, .semibold))
            .foregroundStyle(Theme.text)
            .frame(width: 44, height: 44)
            .background(Theme.surface, in: Circle())
            .contentShape(Circle())
    }
}

/// One day of the strip: a dot for each entry (three at most, then a plus) and a question mark while nobody picks up
/// or brings. Saturday and Sunday have a cool tone of their own; today and the chosen day stay stronger.
struct DayButton: View {
    let mark: DayMark
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(mark.day.shortName)
                    .font(.app(.small, .semibold))
                    .foregroundStyle(isSelected ? Theme.surface : Theme.muted)
                Text("\(mark.number)")
                    .font(.app(.body, .semibold))
                    .foregroundStyle(isSelected ? Theme.surface : Theme.text)
                HStack(spacing: 3) {
                    ForEach(0..<mark.dots, id: \.self) { _ in
                        Circle().fill(isSelected ? Theme.sage : Theme.seed).frame(width: 5, height: 5)
                    }
                    if mark.hasMoreDots {
                        Text("+").font(.app(.tiny, .bold))
                            .foregroundStyle(isSelected ? Theme.sage : Theme.muted)
                    }
                }
                .frame(height: 5)
            }
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(background, in: Theme.card)
            .overlay(alignment: .topTrailing) {
                if mark.question != nil { questionMark }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(mark.spokenText)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("day-\(mark.day.shortName)")
    }

    private var background: Color {
        switch mark.tone(isSelected: isSelected) {
        case .selected: return Theme.accent
        case .today: return Theme.butter
        case .weekend: return Theme.weekend
        case .plain: return Theme.surface
        }
    }

    private var questionMark: some View {
        Text("?")
            .font(.app(.tiny, .bold))
            .foregroundStyle(Theme.surface)
            .frame(width: 18, height: 18)
            .background(Theme.badge, in: Circle())
            .offset(x: 2, y: -4)
    }
}

/// The system's calendar, to go to any day.
struct WeekDateSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var day: Date
    let choose: (Date) -> Void

    var body: some View {
        DatePicker(tr("Zu Datum springen", "Jump to a date"), selection: $day, displayedComponents: .date)
            .datePickerStyle(.graphical)
            .labelsHidden()
            .tint(Theme.accent)
            .environment(\.locale, LanguageManager.shared.language.locale)
            .padding()
            .presentationDetents([.medium])
            .presentationBackground(Theme.background)
            .onChange(of: day) { _, chosen in
                choose(chosen)
                dismiss()
            }
    }
}
