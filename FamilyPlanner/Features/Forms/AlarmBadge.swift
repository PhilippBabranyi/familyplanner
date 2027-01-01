import SwiftUI

/// A small bell that shows an entry has an alarm set for the person it belongs to.
struct AlarmBadge: View {
    var body: some View {
        Image(systemName: "alarm.fill")
            .font(.app(.small, .semibold))
            .foregroundStyle(Theme.muted)
            .accessibilityLabel(tr("Wecker gestellt", "Alarm set"))
            .accessibilityIdentifier("alarm-badge")
    }
}

extension TaskItem {
    /// True if the assigned person's phone will ring for this task: alarm set, a time, an account, not done.
    var ringsAlarm: Bool {
        alarmMinutes != nil && dueTime != nil && status != .done && AlarmFields.ringsFor(assigneeId)
    }
}

extension WeekItem {
    /// True if the assigned person's phone will ring for this entry.
    var ringsAlarm: Bool {
        alarmMinutes != nil && hasTime && !isDone && AlarmFields.ringsFor(assigneeId)
    }
}
