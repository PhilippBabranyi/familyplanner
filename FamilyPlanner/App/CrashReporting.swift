import Foundation
import Sentry

/// Crash and error reports to Sentry. The app holds the family's private data, so only the technical report
/// (stack trace, device model, app version) is sent: no user data, no screenshots, no requests, no tracing.
enum CrashReporting {
    /// The settings in one place, so that a test can check that nothing private is switched on.
    static func configure(_ options: Options) {
        options.dsn = AppConfig.sentryDSN
        options.sendDefaultPii = false
        options.attachScreenshot = false
        options.attachViewHierarchy = false
        options.enableNetworkBreadcrumbs = false
        options.enableCaptureFailedRequests = false
        options.tracesSampleRate = 0
        options.maxBreadcrumbs = 20
        // Texts typed by the family can end up in breadcrumbs; the app does not need them to find a crash.
        options.beforeBreadcrumb = { _ in nil }
        #if DEBUG
        options.debug = true
        #endif
    }

    /// Starts reporting. Not called in UI tests, which run on invented data.
    static func start() {
        SentrySDK.start(options: configureOptions())
    }

    private static func configureOptions() -> Options {
        let options = Options()
        configure(options)
        return options
    }
}
