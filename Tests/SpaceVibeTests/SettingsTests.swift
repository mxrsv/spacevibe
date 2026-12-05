import Foundation
import Testing
@testable import SpaceVibe

/// Settings (spec `docs/specs/2026-11-04-spacevibe-settings.md`): the stored Theme and Font size, the type scale, and the
/// Update wording. No test changes `TypeScale.shared`, which every other suite reads in parallel.
@MainActor
@Suite("Settings")
struct SettingsTests {
    /// A fresh suite and its name; each test removes it with `defer`. The name is an absolute path, so the suite's plist
    /// lives in the temporary folder: a plain name leaves a file in `~/Library/Preferences` even after the removal.
    private func throwawayDefaults() -> (defaults: UserDefaults, suite: String) {
        let suite = FileManager.default.temporaryDirectory.appendingPathComponent("spacevibe-tests-\(UUID().uuidString)").path
        return (UserDefaults(suiteName: suite)!, suite)
    }

    @Test("Theme and Font size are remembered; Dark and Default when nothing is saved")
    func remembers() {
        let (defaults, suite) = throwawayDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = AppearanceStore(defaults: defaults)
        #expect(first.theme == .dark && first.fontSize == .standard)
        first.theme = .system
        first.fontSize = .large
        let second = AppearanceStore(defaults: defaults)
        #expect(second.theme == .system && second.fontSize == .large)
        // The value saved before System existed still reads.
        defaults.set("light", forKey: AppearanceStore.defaultsKey)
        #expect(AppearanceStore(defaults: defaults).theme == .light)
    }

    @Test("a forced store (screenshots) saves nothing")
    func forcedSavesNothing() {
        let (defaults, suite) = throwawayDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let shot = AppearanceStore(defaults: defaults, forced: .light)
        shot.theme = .dark
        shot.fontSize = .large
        #expect(defaults.string(forKey: AppearanceStore.defaultsKey) == nil)
        #expect(defaults.string(forKey: AppearanceStore.fontSizeKey) == nil)
    }

    @Test("the app draws dark whatever Theme holds (PT4)")
    func darkOnly() {
        let (defaults, suite) = throwawayDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        for theme in ThemeSetting.allCases {
            defaults.set(theme.rawValue, forKey: AppearanceStore.defaultsKey)
            #expect(AppearanceStore(defaults: defaults).choice == .dark, "\(theme)")
        }
        #expect(AppearanceStore(defaults: defaults, forced: .light).choice == .dark)
    }

    @Test("a step moves the 12, 14 and 16 roles by 1 pt and leaves figure and display", arguments: FontSizeChoice.allCases)
    func typeScale(choice: FontSizeChoice) {
        for base: CGFloat in [12, 14, 16] {
            let role = SpaceVibeType.role(size: base, step: choice.step, weight: .regular, lineBox: 20)
            #expect(role.size == base + choice.step)
            #expect(role.lineBox == 20)
        }
        #expect(SpaceVibeType.role(size: 72, scales: false, step: choice.step, weight: .semibold, lineBox: 88).size == 72)
    }

    @Test("a measured text width grows at Large and never shrinks at Small")
    func widths() {
        let scale = TypeScale()
        #expect(scale.width(52, at: 14) == 52)
        scale.step = FontSizeChoice.large.step
        #expect(scale.width(52, at: 14) == 56)
        #expect(scale.width(128, at: 12) == 139)
        scale.step = FontSizeChoice.small.step
        #expect(scale.width(52, at: 14) == 52)
    }

    @Test("each Update state has its row name and badge", arguments: [
        (UpdateController.Status.notChecked, "SpaceVibe 0.2.0", nil as SettingsUpdateRow.Badge?),
        (.checking, "Checking for updates\u{2026}", .checking),
        (.upToDate, "Up to date", nil),
        (.available(version: "0.3.0"), "SpaceVibe 0.3.0 is available", .available),
        (.failed, "Check failed", .failed),
        (.unavailable("No feed."), "Checking is off in this build", nil),
    ])
    func updateRows(status: UpdateController.Status, name: String, badge: SettingsUpdateRow.Badge?) {
        let row = SettingsUpdateRow.of(status, lastCheck: nil, version: "0.2.0", isRunning: true, now: Date())
        #expect(row.name == name && row.badge == badge)
    }

    @Test("the last check reads today, yesterday or a date; a failure says what failed; nothing while checking or unavailable")
    func lastCheck() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 4, hour: 15, minute: 30)))
        let earlier = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 4, hour: 9, minute: 14)))
        let yesterday = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 3, hour: 22, minute: 5)))
        let older = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 29, hour: 8, minute: 0)))
        func line(_ date: Date?, _ status: UpdateController.Status = .upToDate) -> String? {
            SettingsWording.lastCheck(status, at: date, now: now, calendar: calendar)
        }
        // The formatter writes local time; only the day words and the shape are pinned here.
        #expect(line(earlier)?.hasPrefix("Checked today at ") == true)
        #expect(line(yesterday)?.hasPrefix("Checked yesterday at ") == true)
        #expect(line(older)?.hasPrefix("Checked Oct 29 at ") == true)
        #expect(line(nil, .notChecked) == "Not checked yet")
        #expect(line(earlier, .checking) == nil)
        #expect(line(earlier, .unavailable("No feed.")) == nil)
        #expect(line(earlier, .failed) == "Could not read the update source.")
    }

    @Test("the app name carries the version when the bundle has one")
    func appName() {
        #expect(SettingsWording.appName(version: "0.1.0") == "SpaceVibe 0.1.0")
        #expect(SettingsWording.appName(version: nil) == "SpaceVibe")
    }
}
