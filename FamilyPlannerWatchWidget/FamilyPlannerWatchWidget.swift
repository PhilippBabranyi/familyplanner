import SwiftUI
import WidgetKit

@main
struct FamilyPlannerWatchWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayComplication()
    }
}

struct ComplicationEntry: TimelineEntry {
    let date: Date
    let content: WidgetContent
}

/// Reads the snapshot that the watch app leaves in the shared folder (it has no login and asks nobody).
struct ComplicationProvider: TimelineProvider {
    private func entry(at date: Date) -> ComplicationEntry {
        ComplicationEntry(date: date, content: .make(snapshot: SnapshotStore.shared.load(), now: date, limit: 8))
    }

    func placeholder(in context: Context) -> ComplicationEntry { entry(at: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (ComplicationEntry) -> Void) {
        completion(entry(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ComplicationEntry>) -> Void) {
        let now = Date()
        let snapshot = SnapshotStore.shared.load()
        let dates = [now] + WidgetContent.refreshDates(snapshot: snapshot, now: now)
        let entries = dates.map { ComplicationEntry(date: $0, content: .make(snapshot: snapshot, now: $0, limit: 8)) }
        // The watch app asks for a new timeline whenever a new snapshot arrives; this is only the safety net.
        let safetyNet = Calendar.current.date(byAdding: .hour, value: 3, to: now) ?? now
        completion(Timeline(entries: entries, policy: .after(safetyNet)))
    }
}

struct TodayComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodayComplication", provider: ComplicationProvider()) { entry in
            ComplicationView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName(tr("Heute", "Today"))
        .description(tr("Nächster Termin und offene Abholung.", "Next appointment and open pickup."))
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct ComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ComplicationEntry

    var body: some View {
        switch family {
        case .accessoryRectangular: rectangular
        case .accessoryInline: Text(entry.content.inlineLine)
        case .accessoryCorner: corner
        default: circular
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(entry.content.complicationLines(limit: 3).enumerated()), id: \.offset) { _, line in
                Text(line).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// An open pickup shows the car, otherwise the number of things that are left today.
    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            if entry.content.pickupIsOpen {
                Text("🚗").font(.title3)
            } else if let count = entry.content.circularCount {
                Text("\(count)").font(.title3.bold())
            } else {
                Image(systemName: "calendar")
            }
        }
    }

    private var corner: some View {
        Text(entry.content.circularCount.map(String.init) ?? "–")
            .widgetLabel(entry.content.cornerLabel)
    }
}
