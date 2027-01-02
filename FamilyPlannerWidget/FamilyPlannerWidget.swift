import SwiftUI
import WidgetKit

@main
struct FamilyPlannerWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
    }
}

struct TodayEntry: TimelineEntry {
    let date: Date
    let content: WidgetContent
}

struct TodayProvider: TimelineProvider {
    private func entry(at date: Date, limit: Int = 8) -> TodayEntry {
        TodayEntry(date: date, content: .make(snapshot: SnapshotStore.shared.load(), now: date, limit: limit))
    }

    func placeholder(in context: Context) -> TodayEntry { entry(at: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(entry(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let now = Date()
        let snapshot = SnapshotStore.shared.load()
        let dates = [now] + WidgetContent.refreshDates(snapshot: snapshot, now: now)
        let entries = dates.map { TodayEntry(date: $0, content: .make(snapshot: snapshot, now: $0, limit: 8)) }
        // The app asks for a new timeline whenever it leaves a new snapshot; this is only the safety net.
        let safetyNet = Calendar.current.date(byAdding: .hour, value: 6, to: now) ?? now
        completion(Timeline(entries: entries, policy: .after(safetyNet)))
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodayWidget", provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
                .containerBackground(WidgetTheme.background, for: .widget)
        }
        .configurationDisplayName(tr("Heute", "Today"))
        .description(tr("Termine, Aufgaben und Abholung von heute.", "Today's appointments, tasks and pickups."))
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline, .accessoryCircular
        ])
    }
}
