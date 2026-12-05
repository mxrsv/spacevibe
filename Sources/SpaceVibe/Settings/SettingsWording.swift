import Foundation

/// The update check's time and the app's name, as Settings › Updates says them (`SettingsUpdateRow`). Pure, so the tests pin
/// it without a window.
enum SettingsWording {
    /// "Checked today at 14:02", "Checked yesterday at 09:15", "Checked Oct 29 at 14:02"; after a failed check, what went
    /// wrong (`Check Now` beside it is the way out); nil while checking or when this launch cannot update.
    static func lastCheck(_ status: UpdateController.Status, at date: Date?, now: Date, calendar: Calendar = .current) -> String? {
        switch status {
        case .checking, .unavailable: return nil
        case .failed: return "Could not read the update source."
        case .notChecked, .upToDate, .available: break
        }
        guard let date else { return "Not checked yet" }
        let time = formatted(date, "HH:mm", locale: "en_GB")
        if calendar.isDate(date, inSameDayAs: now) { return "Checked today at \(time)" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return "Checked yesterday at \(time)"
        }
        return "Checked \(formatted(date, "MMM d", locale: "en_US")) at \(time)"
    }

    /// "SpaceVibe 0.1.0", or "SpaceVibe" outside an app bundle.
    static func appName(version: String?) -> String {
        version.map { "\(SpaceVibeMark.productName) \($0)" } ?? SpaceVibeMark.productName
    }

    private static func formatted(_ date: Date, _ format: String, locale: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: locale)
        formatter.dateFormat = format
        return formatter.string(from: date)
    }
}
