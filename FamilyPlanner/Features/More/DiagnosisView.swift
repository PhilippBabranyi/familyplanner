import SwiftUI
import UserNotifications

/// "Mehr > Diagnose": the few facts that tell whether sync, push and the daily hints work.
struct DiagnosisView: View {
    let source: FamilyDataSource
    let lastSync: () -> Date?
    let back: () -> Void
    @State private var lines: [DiagnosisLine] = []

    private var summary: String { DiagnosisReport.summary(of: lines) }

    var body: some View {
        ScrollView {
            content
        }
        .scrollIndicators(.hidden)
        .refreshable { await refresh() }
        .task { await refresh() }
        .accessibilityIdentifier("screen-diagnosis")
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button(action: back) {
                Label("Mehr", systemImage: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .accessibilityIdentifier("diagnosis-back")
            Text("Diagnose")
                .font(Theme.display(36))
                .foregroundStyle(Theme.text)
            if !lines.isEmpty {
                Text(summary)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(summary == "Alles in Ordnung" ? Theme.accent : Theme.pickupOpen)
                    .accessibilityIdentifier("diagnosis-summary")
            }
            ForEach(lines) { line in
                row(line)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 110)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ line: DiagnosisLine) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(line.title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.muted)
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: line.level == .warning ? "exclamationmark.triangle" : "checkmark.circle")
                    .foregroundStyle(line.level == .warning ? Theme.accent : Theme.muted)
                    .opacity(line.level == .neutral ? 0 : 1)
                Text(line.value)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.text)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    private func refresh() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        let allowed = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
        let status = try? await source.loadDigestStatus()
        let lastMail = (try? await source.loadLastMailAt()) ?? nil
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        lines = DiagnosisReport(
            appVersion: "\(version) (\(build))",
            lastSync: lastSync(),
            pushAllowed: allowed,
            pushRegisteredAt: PushState.registeredAt,
            digest: status,
            alarm: SystemAlarmCenter.make() == nil ? nil : AlarmScheduler.status(),
            lastMailAt: lastMail,
            now: Date()
        ).lines
    }
}
