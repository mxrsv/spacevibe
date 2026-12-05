import Foundation

/// The panes of the Settings page (PT-R7, mock `src/pages/settings.mjs` `PANES`), in the list's order. The raw value is the
/// page's selection in the route (`FrameRoute.selection`), so ⌘, and the workspace card can open a pane.
enum SettingsPane: String, CaseIterable, Identifiable, Sendable {
    case general, clis, limits, data, updates

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .clis: "CLIs"
        case .limits: "Limits"
        case .data: "Data"
        case .updates: "Updates"
        }
    }

    /// The Lucide icon of the pane's kind tile, in the list and the panel title.
    var icon: FrameIcon {
        switch self {
        case .general: .slidersHorizontal
        case .clis: .terminalWindow
        case .limits: .limits
        case .data: .hardDrives
        case .updates: .arrowClockwise
        }
    }

    /// The quiet line under the pane's name in the list (the mock's `PANES` summaries).
    var summary: String {
        switch self {
        case .general: "Open at login, appearance, session widget"
        case .clis: "Show and compare each CLI"
        case .limits: "Weekly countdown, status-line capture"
        case .data: "Data folder, journal, SpaceVibe trash"
        case .updates: "Version and automatic checks"
        }
    }

    /// The panel's sub-line under the pane's title (`Settings · <PANE_SUB>`).
    var panelLine: String {
        switch self {
        case .general: "Settings · how SpaceVibe starts and looks"
        case .clis: "Settings · which CLIs show and which Balance compares"
        case .limits: "Settings · when countdowns start and where limits come from"
        case .data: "Settings · what SpaceVibe keeps on this Mac"
        case .updates: "Settings · version and automatic checks"
        }
    }

    /// The panes whose name or summary match the header search, in list order.
    static func matching(_ query: FrameSearchQuery) -> [SettingsPane] {
        query.filter(allCases) { [$0.title, $0.summary] }
    }

    /// The pane a route selection names; General for none or an unknown one.
    static func selected(_ selection: String?) -> SettingsPane {
        selection.flatMap(SettingsPane.init(rawValue:)) ?? .general
    }
}

/// What the panes read from the frame's store (AR2), as one value: the registry (CLIs pane), the status-line snapshot and
/// whether `limits.read` answered (Limits pane), and `journal.history` (Data pane, the Journal window). A screenshot passes
/// its own.
struct SettingsFacts: Equatable, Sendable {
    var registry: [CoreRegistryCLI] = []
    var statuslineAt: Date?
    /// Nil before the store has asked.
    var limits: FrameSourceState?
    var journal: CoreJournalHistory?
    var journalState: FrameSourceState?
    /// The CLIs the default Balance pins may take (`CLIPreferences.installedForBalance`); nil before `loadout.rows`.
    var installedForBalance: Set<String>?

    init(registry: [CoreRegistryCLI] = [], statuslineAt: Date? = nil, limits: FrameSourceState? = nil,
         journal: CoreJournalHistory? = nil, journalState: FrameSourceState? = nil) {
        self.registry = registry
        self.statuslineAt = statuslineAt
        self.limits = limits
        self.journal = journal
        self.journalState = journalState
    }

    @MainActor
    init(store: FrameStore?) {
        guard let store else { return }
        registry = store.snapshot.registry
        statuslineAt = FrameWorld.statuslineAt(store.snapshot)
        limits = store.states[.limits]
        journal = store.snapshot.journal
        journalState = store.states[.journal]
        installedForBalance = CLIPreferences.installedForBalance(store.snapshot.loadout?.folders)
    }
}

// MARK: CLIs

/// One line of Settings › CLIs: the logo, the name, what SpaceVibe can show for it, and its Show and Balance switches
/// (the mock's `cliRows`).
struct SettingsCLIRow: Identifiable, Equatable, Sendable {
    let cli: CLIIdentity
    /// "Skills · Subagents · Hooks · Rules · Logs · Limits", or "Nothing SpaceVibe can show".
    let supports: String
    let isShown: Bool
    /// False for the last shown CLI ("Show guard").
    let canChangeShow: Bool
    let isPinned: Bool
    /// False for a CLI without Skills or Subagents, and for an unpinned one while three are pinned.
    let canChangePin: Bool

    var id: String { cli.id }

    @MainActor
    static func rows(registry: [CoreRegistryCLI], preferences: CLIPreferences, installed: Set<String>? = nil) -> [SettingsCLIRow] {
        let hidden = preferences.hidden(in: registry)
        let shownCount = registry.filter { !hidden.contains($0.id) }.count
        let pins = preferences.pins(in: registry, installed: installed)
        return registry.map { cli in
            let isShown = !hidden.contains(cli.id)
            let canBalance = CLIPreferences.canBalance(cli)
            let isPinned = canBalance && pins.contains(cli.id)
            return SettingsCLIRow(
                cli: CLIIdentity(id: cli.id, name: cli.name), supports: supportText(cli.supports),
                isShown: isShown, canChangeShow: !(isShown && shownCount <= 1),
                isPinned: isPinned, canChangePin: canBalance && (isPinned || pins.count < CLIPreferences.maxPins))
        }
    }

    static func supportText(_ supports: CoreRegistrySupports) -> String {
        let parts: [(Bool, String)] = [(supports.skill, "Skills"), (supports.agent, "Subagents"), (supports.hook, "Hooks"),
                                       (supports.rule, "Rules"), (supports.logs, "Logs"), (supports.limits, "Limits")]
        let on = parts.filter(\.0).map(\.1)
        return on.isEmpty ? "Nothing SpaceVibe can show" : on.joined(separator: " · ")
    }

    /// The pane's footnote; a sentence more once three are pinned.
    static func footnote(pinCount: Int) -> String {
        let base = "Show hides a CLI from every list (one stays shown); removing a shared file still names it. Balance compares "
            + "the pinned CLIs: two to three, and only CLIs that hold Skills or Subagents."
        return pinCount >= CLIPreferences.maxPins ? base + " Three are pinned; unpin one to pin another." : base
    }

    /// The sentence for a refused switch, shown in the error toast.
    static func refusal(_ refusal: CLIPreferences.Refusal, name: String) -> String {
        switch refusal {
        case .lastShown: "\(name) is the only CLI shown; one stays shown. Nothing changed."
        case .cannotBalance: "\(name) holds no Skills or Subagents, so Balance cannot compare it. Nothing changed."
        case .pinsFull: "Three CLIs are pinned; unpin one to pin \(name). Nothing changed."
        case .noPartner: "\(name) is the only CLI that holds Skills or Subagents, so Balance has nothing to compare. Nothing changed."
        }
    }

    /// The sentence when a Balance switch moved a second one (RD55): nil when it moved only itself or was refused.
    static func pinNote(_ change: CLIPreferences.PinChange, registry: [CoreRegistryCLI]) -> String? {
        let name = { (id: String) in registry.first { $0.id == id }?.name ?? id }
        switch change {
        case .alsoUnpinned: return "Balance needs two CLIs, so it is off."
        case .alsoPinned(let partner): return "Pinned \(name(partner)) too: Balance compares two CLIs."
        case .changed, .refused: return nil
        }
    }
}

// MARK: Limits

/// Settings › Limits: the Weekly countdown lead (RD33) and the status-line capture's two copy commands (RD24, S-R4: the app
/// copies, the user runs them), with the age of the last snapshot.
enum SettingsLimitsWording {
    static let weeklyCountdown = "Weekly countdown"
    static let weeklyCountdownDetail = "How long before a Weekly Window resets its countdown starts. The 5-hour Window always counts its last hour."
    static let capture = "Status-line capture"
    static let footnote = "SpaceVibe copies the command; you run it in a terminal. Removing restores your original status line."
    static let copyInstall = "Copy Install Command"
    static let copyRemove = "Copy Remove Command"

    /// What the capture row says about the newest snapshot: its age, none yet, or that `limits.read` failed (Unmeasurable).
    static func snapshot(_ facts: SettingsFacts, now: Date) -> String {
        if let at = facts.statuslineAt { return "Last snapshot \(LimitsWording.ago(now.timeIntervalSince(at)))." }
        switch facts.limits {
        case .failed: return "Unmeasurable: the last snapshot could not be read."
        case .loading, nil: return "Reading the last snapshot\u{2026}"
        case .ready: return "No snapshot yet, so Claude Code Windows are Unmeasurable."
        }
    }

    /// The core's own sentence for a failed read, for the row's tooltip; nil otherwise.
    static func failure(_ facts: SettingsFacts) -> String? {
        if case .failed(let message) = facts.limits { return message }
        return nil
    }

    /// `'<helper>' statusline install` / `uninstall` for the core inside the app bundle (the same line as Limits).
    @MainActor
    static func command(remove: Bool, helper: URL = CoreEnvironment.binaryURL()) -> String {
        StatuslineCommand.capture(helper: helper, subcommand: remove ? "uninstall" : "install")
    }
}

// MARK: Data

/// Settings › Data: SpaceVibe's own folder, the Journal and SpaceVibe's trash, shown and never emptied (RD25: emptying it
/// would end every pending Undo).
enum SettingsDataWording {
    static let dataFolder = "Data folder"
    static let journal = "Journal"
    static let journalKept = "kept for up to 200 changes or 30 days"
    static let showJournal = "Show Journal"
    static let trash = "SpaceVibe trash"
    static let trashDetail = "What you removed, kept so Undo can restore it for up to 30 days. A removed Hook leaves a copy of "
        + "settings.json."
    static let revealInFinder = "Reveal in Finder"
    static let trashMissing = "Nothing removed yet."

    /// "12 changes, kept for up to 200 changes or 30 days" from `journal.history`; the rule alone while it is not read, and
    /// the read's failure said as such, never as zero.
    static func journalDetail(_ facts: SettingsFacts) -> String {
        if let entries = facts.journal?.entries {
            return NumberWording.plural(entries.count, "change", "changes") + ", " + journalKept
        }
        if case .failed = facts.journalState { return "The Journal could not be read. Changes are " + journalKept + "." }
        return "Changes are " + journalKept + "."
    }

    /// SpaceVibe's data folder: `SPACEVIBE_HOME` in a development build that sets it, as the core resolves it
    /// (`roots.Resolve`), else `~/.spacevibe`.
    static func dataFolder(environment: [String: String] = ProcessInfo.processInfo.environment,
                           home: String = NSHomeDirectory(), overridesAllowed: Bool = CoreEnvironment.overridesAllowed()) -> URL {
        if overridesAllowed, let path = environment[CoreEnvironment.variable("HOME")], !path.isEmpty {
            return URL(fileURLWithPath: path, isDirectory: true)
        }
        return URL(fileURLWithPath: home, isDirectory: true).appendingPathComponent(".spacevibe", isDirectory: true)
    }

    /// Where removed items wait for Undo (`<data>/trash`, `mutate/trash.go`).
    static func trashFolder(in data: URL) -> URL { data.appendingPathComponent("trash", isDirectory: true) }

    /// "~/.spacevibe" for a folder under `home`.
    static func shown(_ url: URL, home: String = NSHomeDirectory()) -> String {
        let path = url.path
        guard path == home || path.hasPrefix(home + "/") else { return path }
        return "~" + path.dropFirst(home.count)
    }
}

/// Settings › Updates' first row (the mock's `U` states): what the last check found, the line under it, the list row's badge
/// and the row's button. Sparkle is the only request the app makes (S-R5): a build that cannot update (no feed URL, a test
/// or fixture launch) says so and its Check Now is disabled. Pure, so the tests pin it without a window.
struct SettingsUpdateRow: Equatable, Sendable {
    enum Badge: Equatable, Sendable { case checking, available, failed }
    enum Action: Equatable, Sendable {
        /// Check Now; `isEnabled` false when this build cannot update, `isLoading` while a check runs.
        case checkNow(isEnabled: Bool, isLoading: Bool)
        /// View Update: Sparkle's own window (installing always takes a click).
        case viewUpdate
    }

    let name: String
    let line: String
    let badge: Badge?
    let action: Action

    static let checkNow = "Check Now"
    static let viewUpdate = "View Update"
    static let automatic = "Check automatically"
    static let automaticDetail = "Once a day. Installing always takes a click."
    static let offName = "Checking is off in this build"
    static let checkingLine = "Reading the update feed"
    static let failedLine = "Could not reach the update feed. Check your connection, then try again."

    static func of(_ status: UpdateController.Status, lastCheck: Date?, version: String?, isRunning: Bool, now: Date,
                   calendar: Calendar = .current) -> SettingsUpdateRow {
        let checked = SettingsWording.lastCheck(status, at: lastCheck, now: now, calendar: calendar) ?? ""
        // "You have 0.2.0 · checked today at 14:02": the installed version, shown here since the page has no hero (D49).
        let line = version.map { "You have \($0) · " + checked.prefix(1).lowercased() + checked.dropFirst() } ?? checked
        switch status {
        case .unavailable(let reason):
            return SettingsUpdateRow(name: offName, line: reason, badge: nil, action: .checkNow(isEnabled: false, isLoading: false))
        case .checking:
            return SettingsUpdateRow(name: "Checking for updates\u{2026}", line: checkingLine, badge: .checking,
                                     action: .checkNow(isEnabled: false, isLoading: true))
        case .failed:
            return SettingsUpdateRow(name: "Check failed", line: failedLine, badge: .failed, action: .checkNow(isEnabled: isRunning, isLoading: false))
        case .available(let next):
            return SettingsUpdateRow(name: "\(SettingsWording.appName(version: next)) is available", line: line, badge: .available,
                                     action: .viewUpdate)
        case .upToDate:
            return SettingsUpdateRow(name: "Up to date", line: line, badge: nil, action: .checkNow(isEnabled: isRunning, isLoading: false))
        case .notChecked:
            return SettingsUpdateRow(name: SettingsWording.appName(version: version), line: checked, badge: nil,
                                     action: .checkNow(isEnabled: isRunning, isLoading: false))
        }
    }
}
