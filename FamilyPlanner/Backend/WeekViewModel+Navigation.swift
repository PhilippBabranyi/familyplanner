import Foundation

extension WeekViewModel {
    /// Back to the current week with today picked.
    func goToToday() {
        focus(on: today)
    }
}
