import Foundation
import SwiftUI

/// `SPACEVIBE_SHOT_SCREEN=settings`: the Settings page of the dark mock (PT7, PT-R7) in the frame at 1440 x 900, in both looks,
/// dark only (PT4), from synthetic data at a fixed clock, each named after the mock shot it pairs with (`out/<name>.png`),
/// plus the Journal window's states. Preferences, the login item and the updater are in memory and the updater never starts,
/// so nothing is read from or saved to the machine. `SPACEVIBE_SHOT_STATE=<scenario>` draws one scenario (`journal` the
/// Journal window only); unset draws everything.
///
/// - `frame-settings-1440-<look>-dark.png` (`settings`): General, up to date.
/// - `frame-settings-update-…` (`settings-update`), `frame-settings-update-failed-…` (`settings-update-failed`),
///   `frame-settings-checking-…` (`settings-checking`): Updates while an update is found, after a failed check, while checking.
/// - `frame-settings-off-…`: Updates in a build without a feed URL (S-R5), and `frame-settings-clis-…`, `-limits-…`,
///   `-data-…`: the panes the mock does not draw (`notshown.md` "Settings").
/// - `journal-window-<state>-<look>-dark.png`: the Journal window's rows, empty, unreadable and still reading.
@MainActor
enum SettingsFrameShots {
    static let journalKey = "journal"

    enum Scenario: String, CaseIterable {
        case normal, update, updateFailed = "update-failed", checking, off, clis, limits, data

        /// The state part of the shot's name; nil for the mock's default `settings`.
        var fileState: String? { self == .normal ? nil : rawValue }

        var pane: SettingsPane {
            switch self {
            case .normal: .general
            case .update, .updateFailed, .checking, .off: .updates
            case .clis: .clis
            case .limits: .limits
            case .data: .data
            }
        }

        var status: UpdateController.Status {
            switch self {
            case .update: .available(version: "0.3.0")
            case .updateFailed: .failed
            case .checking: .checking
            case .off: .unavailable("This build has no update source. Install a release build to receive updates.")
            case .normal, .clis, .limits, .data: .upToDate
            }
        }
    }

    /// Sat 21 Nov 2026, 14:30 on this Mac's clock, as the mock's; the last check at 14:02 the same day.
    static var now: Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 21, hour: 14, minute: 30)) ?? Date()
    }

    static func run(into directory: URL, state key: String?) throws {
        let key = key ?? "all"
        guard key == "all" || key == journalKey || Scenario(rawValue: key) != nil else {
            throw ShotHarness.Failure("unknown SPACEVIBE_SHOT_STATE \(key) (all, \(journalKey), "
                + Scenario.allCases.map(\.rawValue).joined(separator: ", ") + ")")
        }
        let suite = "dev.spacevibe.shots.settings.\(UUID().uuidString)"
        guard let glanceDefaults = UserDefaults(suiteName: suite) else {
            throw ShotHarness.Failure("could not open the throwaway defaults suite \(suite)")
        }
        defer { glanceDefaults.removePersistentDomain(forName: suite) }
        let glance = GlancePreferences(defaults: glanceDefaults)
        glance.isEnabled = true
        let updates = AppEnvironment.shared.updates
        for choice in ShotRenderer.appearances {
            for look in ShotRenderer.frameLooks {
                for scenario in Scenario.allCases where key == "all" || key == scenario.rawValue {
                    updates.version = "0.2.0"
                    updates.build = "3"
                    updates.isRunning = scenario != .off
                    updates.automaticChecks = scenario != .off
                    updates.status = scenario.status
                    updates.lastCheck = now.addingTimeInterval(-28 * 60)
                    let state = scenario.fileState.map { "-\($0)" } ?? ""
                    try ShotRenderer.write(view(scenario, look: look, choice: choice, glance: glance, updates: updates),
                                           name: "frame-settings\(state)-\(Int(ShotRenderer.size.width))-\(look)",
                                           choice: choice, to: directory)
                    // No mock pair: General in the compact window (`system.md` section 6), its pane opened as the sheet.
                    if scenario == .normal {
                        let compact = ShotRenderer.compactSize
                        try ShotRenderer.write(view(scenario, look: look, choice: choice, glance: glance, updates: updates, size: compact),
                                               name: "frame-settings-compact-\(Int(compact.width))-\(look)", choice: choice, to: directory)
                    }
                }
                if key == "all" || key == journalKey {
                    for (name, facts) in journalStates() {
                        let view = JournalWindow(preview: facts)
                            .frameLookRoot(forced: look)
                            .spaceVibeRoot(appearance: AppearanceStore(forced: choice), toasts: ToastCenter(announce: false), env: .shared)
                        try ShotRenderer.write(view, name: "journal-window-\(name)-\(look)", choice: choice, to: directory, fullHeight: true)
                    }
                }
            }
        }
    }

    private static func view(_ scenario: Scenario, look: MaterialLook, choice: AppearanceChoice, glance: GlancePreferences,
                             updates: UpdateController, size: CGSize = ShotRenderer.size) -> some View {
        let context = context(glance: glance)
        let row = SettingsUpdateRow.of(updates.status, lastCheck: updates.lastCheck, version: updates.version,
                                       isRunning: updates.isRunning, now: now)
        let appearance = AppearanceStore(forced: choice)
        appearance.look = look
        return AppFrame(page: .settings, env: AppEnvironment.shared, look: look, sidebarValues: FrameSidebarValues.none, windowSize: size,
                        inspectorOpen: true) { _, _ in
            FramePageContent(searchItems: "settings",
                             body: AnyView(SettingsListCard(selection: scenario.pane, update: row)),
                             inspector: AnyView(SettingsPanel(pane: scenario.pane, context: context)),
                             ownsPanel: true)
        }
        .spaceVibeRoot(appearance: appearance, toasts: ToastCenter(announce: false), env: AppEnvironment.shared)
        .frame(width: size.width, height: size.height)
    }

    /// Two CLIs (the core reads two, PT-R5), a snapshot 12 minutes old, four Journal entries, Open at login off.
    static func context(glance: GlancePreferences) -> SettingsPaneContext {
        let journal = journalStates(now: now).first?.1.journal
        let facts = SettingsFacts(registry: registry, statuslineAt: now.addingTimeInterval(-720), limits: .ready,
                                  journal: journal, journalState: .ready)
        return SettingsPaneContext(
            facts: facts, now: now, cli: CLIPreferences(defaults: nil), glance: glance,
            countdown: LimitsCountdownPreferences(defaults: nil), loginItem: LoginItem(service: StandInLoginItem(status: .off)),
            dataFolder: SettingsDataWording.dataFolder(environment: [:]), toast: { _, _ in }, showJournal: {})
    }

    static let registry = [
        CoreRegistryCLI(id: "claude", name: "Claude Code",
                        supports: CoreRegistrySupports(skill: true, agent: true, hook: true, rule: true, logs: true, limits: true)),
        CoreRegistryCLI(id: "codex", name: "Codex",
                        supports: CoreRegistrySupports(skill: true, agent: true, hook: true, rule: true, logs: true, limits: true)),
    ]

    /// Rows (one undone, one with a very long label in two lines, one from last year with its year), empty, unreadable, and
    /// still reading. The rows are dated from `now`: just now, earlier today, three days ago, a year ago.
    static func journalStates(now: Date = Date()) -> [(String, SettingsFacts)] {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let ago = { (minutes: Double) in formatter.string(from: now.addingTimeInterval(-minutes * 60)) }
        let entries = [
            CoreJournalEntry(id: "j3", at: ago(2), label: "Removed ponytail from Codex", undone: false, count: 1),
            CoreJournalEntry(id: "j2", at: ago(48), label: "Changed Bash(git push:*) from Allow to Ask", undone: true, count: 1),
            CoreJournalEntry(id: "j1", at: ago(3 * 24 * 60),
                             label: "Removed 12 Skills, Subagent review-every-pull-request-before-it-merges-into-the-main-branch and 3 Hooks",
                             undone: false, count: 16),
            CoreJournalEntry(id: "j0", at: ago(366 * 24 * 60), label: "Added Bash(git log:*) as Allow in ~/.claude/settings.json",
                             undone: false, count: 1),
        ]
        return [
            ("rows", SettingsFacts(journal: CoreJournalHistory(entries: entries), journalState: .ready)),
            ("empty", SettingsFacts(journal: CoreJournalHistory(entries: []), journalState: .ready)),
            ("error", SettingsFacts(journalState: .failed("The Journal could not be read: ~/.spacevibe/journal.json is not valid JSON."))),
            ("pending", SettingsFacts(journalState: .loading)),
        ]
    }
}
