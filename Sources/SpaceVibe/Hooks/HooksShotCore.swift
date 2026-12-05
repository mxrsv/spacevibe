import Foundation

/// The in-memory engine the Hooks shots read (`HooksFrameShots`): the dark mock's Hook set (`src/pages/hooks.mjs` `H`, synthetic
/// names only, S-R2) in each page state the fixture home cannot hold. Never used outside shot mode.
final class HooksShotCore: CoreService, @unchecked Sendable {
    enum Scenario: String, CaseIterable, Sendable {
        /// The mock's set at 2 CLIs.
        case normal
        /// The mock's set, then every `loadout.rows` after `failLaterReads` fails: the rows are the last reading.
        case stale
        /// The same set with the registry at 10 CLIs (RD-R10: one shape).
        case many
        /// No Hook in any CLI.
        case empty
        /// The usage scan never ends: rows with pending Runs.
        case scanning
        /// `~/.codex` unreadable: Codex cells unknown, the banner.
        case error
        /// `loadout.rows` refused: nothing read.
        case failed
        /// The mock's break-ui data (`src/x-data.js`): long commands, huge counts, emoji, 60 rows.
        case worst
        /// A removal the core refuses (the mock's `writefail`).
        case refused
    }

    let scenario: Scenario
    private let lock = NSLock()
    /// Members a shot removed: the next `loadout.rows` leaves them out, as the real core would.
    private var removed: Set<String> = []
    /// The stale scenario's later reads fail from here on (the shot sets it once the page has read).
    private var failsReads = false
    func failLaterReads() { lock.withLock { failsReads = true } }

    init(_ scenario: Scenario) { self.scenario = scenario }

    private func refuse(_ method: String) -> CoreError { CoreError("\(method) is not served in a shot.", status: 501) }

    // MARK: Reads

    func initialize() async throws -> CoreInitializeResult { throw refuse("initialize") }

    func clisRegistry() async throws -> CoreRegistryResult { CoreRegistryResult(clis: scenario == .many ? Self.registry10 : Self.registry2) }

    func inventoryRead() async throws -> CoreInventorySnapshot {
        CoreInventorySnapshot(items: [], hooks: [], problems: [], events: Self.events, roots: Self.roots)
    }

    func usageScan(progress: (@Sendable (CoreUsageProgress) -> Void)?) async throws -> CoreUsageResult {
        if scenario == .scanning { try await Task.sleep(for: .seconds(3600)) }
        let cli = CoreCLITotals(skill: [:], agent: [:], hook: [:])
        let window = CoreLogWindow(files: 0, oldest: nil, newest: nil)
        return CoreUsageResult(totals: CoreUsageTotals(claude: cli, codex: cli), sessions: CoreUsageSessions(claude: 0, codex: 0),
                               windows: CoreUsageWindows(claude: window, codex: window), files: 0)
    }

    func loadoutRows() async throws -> CoreLoadoutRows {
        if scenario == .failed { throw CoreError("~/.claude/settings.json and ~/.codex/hooks.json could not be read.", status: 500) }
        if scenario == .stale, lock.withLock({ failsReads }) { throw CoreError("The core stopped before it answered.", status: 500) }
        let registry = scenario == .many ? Self.registry10 : Self.registry2
        let hooks: [CoreInventoryHook] = switch scenario {
        case .empty: []
        case .worst: Self.worst
        // While the scan runs the core counts nothing yet: every counted cell reads Scanning.
        case .scanning: Self.sample.map(Self.scanning)
        case .error: Self.sample.filter { $0.cli == .claude }.map { Self.withCodex($0, .unknown) }
        default: Self.sample
        }
        let gone = lock.withLock { removed }
        return CoreLoadoutRows(usage: scenario == .scanning ? .scanning : .ready, items: [],
                               hooks: hooks.filter { !gone.contains($0.id) }.map { Self.filled($0, registry: registry) },
                               problems: [], events: Self.events, roots: Self.roots, countsByScope: [:], rowFlags: [:])
    }

    func activityRead() async throws -> CoreActivityReport { Self.noActivity }
    func activitySubscribe() -> AsyncThrowingStream<CoreActivityReport, Error> {
        AsyncThrowingStream { $0.yield(Self.noActivity) }
    }
    func activityStop(cli: CoreCLI, id: String) async throws -> CoreStopResult { throw refuse("activity.stop") }
    func journalHistory() async throws -> CoreJournalHistory { CoreJournalHistory(entries: []) }
    func limitsRead() async throws -> CoreLimitsResult { CoreLimitsResult(limits: []) }
    func rulesSnapshot(scope: CoreRuleScope, dir: String?, refreshProjects: Bool) async throws -> CoreRulesSnapshot { throw refuse("rules.snapshot") }

    // MARK: Writes

    func loadoutRemoveItem(id: String) async throws -> CoreEntryResult {
        if scenario == .refused {
            throw CoreError("Couldn\u{2019}t remove lint-staged.sh: ~/.claude/settings.json changed since SpaceVibe read it. Nothing changed.", status: 409)
        }
        _ = lock.withLock { removed.insert(id) }
        return CoreEntryResult(entry: CoreJournalEntry(id: "shot-1", at: "2026-11-21T10:00:00.000Z", label: "Removed PreToolUse hook from Claude Code",
                                                       undone: false, count: 1))
    }

    func loadoutRemoveMany(ids: [String]) async throws -> CoreRemoveManyResult {
        if scenario == .refused {
            throw CoreError("Couldn\u{2019}t remove lint-staged.sh: ~/.claude/settings.json changed since SpaceVibe read it. Nothing changed.", status: 409)
        }
        lock.withLock { removed.formUnion(ids) }
        return CoreRemoveManyResult(entry: CoreJournalEntry(id: "shot-1", at: "2026-11-21T10:00:00.000Z", label: "Removed hook", undone: false, count: 1),
                                    lost: ["claude"])
    }

    func loadoutCopyTo(id: String, targets: [String]) async throws -> CoreCopyToResult { throw refuse("loadout.copyTo") }
    func loadoutRemoveFrom(id: String, clis: [String]) async throws -> CoreRemoveFromResult { throw refuse("loadout.removeFrom") }
    func rulesRemoveMany(scope: CoreRuleScope, dir: String?, ids: [String]) async throws -> CoreEntryResult { throw refuse("rules.removeMany") }
    func findingsKept() async throws -> CoreKeptFindings { CoreKeptFindings(kept: []) }
    func findingsKeep(id: String) async throws -> CoreEntryResult { throw refuse("findings.keep") }
    func findingsUnkeep(id: String) async throws -> CoreEntryResult { throw refuse("findings.unkeep") }
    func loadoutCopyToOther(id: String) async throws -> CoreEntryResult { throw refuse("loadout.copyToOther") }
    func loadoutRemoveDeadHooks(cli: CoreCLI) async throws -> CoreEntryResult { throw refuse("loadout.removeDeadHooks") }
    func journalUndo(id: String) async throws -> CoreUndoResult { throw refuse("journal.undo") }
    func rulesPreview(scope: CoreRuleScope, dir: String?, capability: CoreCapability, verdict: CoreVerdict) async throws -> CoreCapabilityPreview { throw refuse("rules.preview") }
    func rulesSetCapability(scope: CoreRuleScope, dir: String?, capability: CoreCapability, verdict: CoreVerdict) async throws -> CoreSetCapabilityResult { throw refuse("rules.setCapability") }
    func rulesAdd(scope: CoreRuleScope, dir: String?, verdict: CoreVerdict, rule: String) async throws -> CoreEntryResult { throw refuse("rules.add") }
    func rulesRemove(scope: CoreRuleScope, dir: String?, verdict: CoreVerdict, rule: String) async throws -> CoreEntryResult { throw refuse("rules.remove") }
    func rulesChangeVerdict(scope: CoreRuleScope, dir: String?, rule: String, from: CoreVerdict, to: CoreVerdict) async throws -> CoreEntryResult { throw refuse("rules.changeVerdict") }
    func rulesChangeVerdicts(scope: CoreRuleScope, dir: String?, to: CoreVerdict, rules: [CoreRuleMove]) async throws -> CoreEntryResult { throw refuse("rules.changeVerdicts") }
    func rulesCheck(rule: String) async throws -> CoreRuleCheck { throw refuse("rules.check") }

    // MARK: Data

    private static let noActivity = CoreActivityReport(sessions: [], failures: [], files: [], unmeasurable: [], stats: CoreActivityStats(logs: 0, truncated: 0))
    private static let roots = ["claude": "~/.claude", "codex": "~/.codex"]
    private static let events: [String: [String]] = [
        "claude": ["SessionStart", "UserPromptSubmit", "PreToolUse", "PermissionRequest", "PostToolUse", "PostToolUseFailure", "Notification",
                   "SubagentStart", "SubagentStop", "Elicitation", "ElicitationResult", "TeammateIdle", "PreCompact", "PostCompact", "Stop",
                   "StopFailure", "SessionEnd"],
        "codex": ["SessionStart", "UserPromptSubmit", "PreToolUse", "PermissionRequest", "PostToolUse", "SubagentStart", "SubagentStop",
                  "Interrupt", "Stop", "SessionEnd"],
    ]

    private static func supports(hook: Bool, logs: Bool = true) -> CoreRegistrySupports {
        CoreRegistrySupports(skill: true, agent: true, hook: hook, rule: false, logs: logs, limits: false)
    }

    static let registry2 = [
        CoreRegistryCLI(id: "claude", name: "Claude Code", supports: CoreRegistrySupports(skill: true, agent: true, hook: true, rule: true, logs: true, limits: true)),
        CoreRegistryCLI(id: "codex", name: "Codex", supports: CoreRegistrySupports(skill: true, agent: true, hook: true, rule: true, logs: true, limits: true)),
    ]

    /// Eight synthetic CLIs after the two read today (RD13's 10-CLI preset): every other one without Hooks.
    static let registry10 = registry2 + (2..<10).map { index in
        CoreRegistryCLI(id: "cli\(index)", name: "Sample CLI \(index)", supports: supports(hook: index % 2 == 0, logs: index % 3 != 0))
    }

    private static func week(_ errors: Int) -> [CoreHookDay] {
        (1...7).map { CoreHookDay(day: "2026-11-\(14 + $0)", runs: 1, errors: $0 == 7 ? errors : 0) }
    }

    private static func counted(_ runs: Int, errors: Int = 0, last7: Int = 0, last: String? = "2026-11-21", note: String? = nil) -> CoreCLICells {
        ["claude": .runs(count: runs, errors: errors, last: runs > 0 ? last : nil, note: note, week: week(last7)), "codex": .missing]
    }

    private static let codexUnmeasurable: CoreCLICells = ["claude": .missing, "codex": .unmeasurable(reason: "Codex logs no hook runs")]

    private static func hook(_ hash: String, cli: CoreCLI = .claude, event: String, matcher: String? = nil, command: String, dead: Bool = false,
                             project: String? = nil, avg: Int? = nil, cells: CoreCLICells) -> CoreInventoryHook {
        let file = project.map { "\($0)/.claude/settings.json" } ?? (cli == .claude ? "~/.claude/settings.json" : "~/.\(cli.rawValue)/hooks.json")
        var made = CoreInventoryHook(
            id: "\(cli.rawValue):hook:\(hash)", cli: cli, kind: .hook, event: event, matcher: matcher, command: command, timeout: nil, async: false,
            owner: "user", removable: project == nil, dead: dead, paths: [], hash: hash, file: file, scope: project == nil ? .global : .project,
            project: project, key: "hook:\(project ?? ""):\(hash)", cells: nil, cliCells: cells,
            usage: avg.map { CoreHookUsage(runs: 1, avgMs: $0, totalMs: 0, errors: 0, last: nil) }
        )
        // When SpaceVibe first saw it: the inspector's Added line (the mock's "80 days ago").
        made.firstSeen = firstSeen
        return made
    }

    /// The mock's `seenOf` for its sample: about eighty days before the shots' week.
    static let firstSeen = "2026-09-03T10:00:00Z"

    /// The dark mock's `H`, in its order (`src/pages/hooks.mjs`): runs and errors as it draws them, the errors also the last 7
    /// days' (the mock's "Errored in 7 days").
    static let sample: [CoreInventoryHook] = [
        hook("h1", event: "PreToolUse", matcher: "Bash", command: "~/.claude/hooks/guard-destructive.sh", cells: counted(412)),
        hook("h2", event: "PreToolUse", matcher: "Edit|Write", command: "~/.claude/hooks/block-env-edit.sh", cells: counted(96, errors: 3, last7: 3)),
        hook("h3", event: "PostToolUse", matcher: "Edit|Write", command: "prettier --write \"$FILE\"", cells: counted(1204, errors: 17, last7: 17)),
        hook("h4", event: "SessionStart", command: "~/.claude/hooks/load-context.sh", cells: counted(58)),
        hook("h5", event: "Stop", command: "~/.claude/hooks/notify-done.sh", cells: counted(203)),
        hook("h6", cli: .codex, event: "Stop", command: "~/.codex/hooks/notify-done.sh", cells: codexUnmeasurable),
        hook("h7", event: "Stop", command: "~/old-dotfiles/notify.sh", dead: true, cells: counted(0)),
        hook("h8", event: "PostToolUse", matcher: "Edit", command: "~/tools/tsc-watch.sh", dead: true, cells: counted(0)),
        hook("h9", event: "PostToolUse", matcher: "Edit", command: "echo checked", project: "~/work/spacevibe-bench", cells: counted(0)),
    ]

    /// The mock's break-ui changes (`src/x-data.js`) plus 50 more Hooks spread over every event, a quoted script path with
    /// spaces and 100 more on PreToolUse, so its node holds a three-digit count (RB-F3).
    static let worst: [CoreInventoryHook] = {
        var hooks = sample
        hooks[0] = hook("h1", event: "PreToolUse", matcher: "Edit|Write|MultiEdit|NotebookEdit", command: "sh '$HOME/.claude/scripts/block-env-edit.sh'", dead: true, cells: counted(0))
        hooks[1] = hook("h2", event: "Stop", command: "sh '$HOME/bin/format-on-save.sh' --fix", dead: true, cells: counted(0))
        hooks[2] = hook("h3", event: "PreToolUse", matcher: "mcp__github__.*",
                        command: "python3 ~/.claude/hooks/guard.py --deny 'rm -rf' --deny 'git push --force' --log ~/Library/Logs/claude-guard/guard.jsonl",
                        avg: 38, cells: counted(4_830_112, errors: 6))
        hooks[3] = hook("h4", event: "PostToolUse", matcher: "Edit|Write", command: "~/.claude/hooks/post-edit-format.sh", avg: 18342, cells: counted(1, errors: 1, last7: 1))
        hooks[4] = hook("h5", event: "SessionStart",
                        command: "bash -c 'cd \"$CLAUDE_PROJECT_DIR\" && npx --yes prettier@3.3.3 --write \"$(jq -r .tool_input.file_path)\" 2>/dev/null || true'",
                        avg: 120, cells: counted(96))
        hooks[5] = hook("h6", event: "UserPromptSubmit", command: "node \"$CLAUDE_PROJECT_DIR\"/.claude/hooks/prompt-log.mjs", cells: counted(0))
        hooks[6] = hook("h7", event: "Notification", command: "osascript -e 'display notification \"Xong r\u{1EDD}i \u{1F389}\" with title \"Claude Code\"'", avg: 61, cells: counted(45))
        let all = events["claude"] ?? []
        hooks += (0..<50).map { index in
            hook("w\(index)", event: all[index % all.count], command: "~/.claude/hooks/a-very-long-hook-name-that-keeps-going-\(index).sh",
                 avg: 10 + index, cells: counted(index * 37))
        }
        hooks.append(hook("wq", event: "PreToolUse", matcher: "Edit|Write",
                          command: "NODE_OPTIONS='--max-old-space-size=8192' npx --yes tsx \"$CLAUDE_PROJECT_DIR/.claude/hooks/kiểm tra – 北京.ts\"",
                          avg: 240, cells: counted(1_006, errors: 3)))
        hooks += (0..<100).map { index in
            hook("wp\(index)", event: "PreToolUse", command: "~/.claude/hooks/pre-tool-\(index).sh", avg: 12, cells: counted(index))
        }
        return hooks
    }()

    private static func scanning(_ hook: CoreInventoryHook) -> CoreInventoryHook {
        var copy = hook
        for (cli, cell) in copy.cliCells ?? [:] { if case .runs = cell { copy.cliCells?[cli] = .scanning } }
        return copy
    }

    private static func withCodex(_ hook: CoreInventoryHook, _ cell: CoreCLICell) -> CoreInventoryHook {
        var copy = hook
        copy.cliCells?["codex"] = cell
        return copy
    }

    /// One cell per registry CLI, as the core sends: Missing, or Not supported for a CLI without Hooks.
    private static func filled(_ hook: CoreInventoryHook, registry: [CoreRegistryCLI]) -> CoreInventoryHook {
        var copy = hook
        for cli in registry where copy.cliCells?[cli.id] == nil { copy.cliCells?[cli.id] = cli.supports.hook ? .missing : .notSupported }
        return copy
    }
}
