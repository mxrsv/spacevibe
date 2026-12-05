import Foundation

/// The in-memory engine the Rules shots read (`RulesFrameShots`): the dark mock's rule files (`pages/rules.mjs` FILES: 21
/// rules in 5 files, synthetic project names only, S-R2), their capability cells as the engine answers them (mock F-E1:
/// global = Read allow, Edit, Run and Network mixed, Push ask, Secrets deny; spacevibe-academy shared = allow, allow, ask,
/// ask, deny, allow) and Codex's settings with one command rule, in each page state the fixture home cannot hold. Writes
/// answer a Journal entry or refuse and change nothing. Never used outside shot mode.
final class RulesShotCore: CoreService, @unchecked Sendable {
    enum Scenario: String, CaseIterable, Sendable {
        case normal, scanning, failed, refused
        /// The first reading succeeds, every later one fails: the stale banner over the last reading.
        case stale
        /// `~/.claude/settings.json` does not parse: its counts unknown, nothing on it written.
        case problem
        /// `rules.check` and `rules.setCapability` never answer: the Add Rule sheet while it checks.
        case slow
    }

    let scenario: Scenario
    private let lock = NSLock()
    private var reads = 0

    init(_ scenario: Scenario) { self.scenario = scenario }

    private func refuse(_ method: String) -> CoreError { CoreError("\(method) is not served in a shot.", status: 501) }
    private static let refusal = "Couldn\u{2019}t change Read: spacevibe-academy/.claude/settings.json changed since SpaceVibe read it. Nothing changed."

    // MARK: Reads

    func initialize() async throws -> CoreInitializeResult { throw refuse("initialize") }
    func clisRegistry() async throws -> CoreRegistryResult { CoreRegistryResult(clis: Self.registry) }

    /// Claude Code and Codex, the agents the core reads today (PT-R5).
    static let registry = ["claude": "Claude Code", "codex": "Codex"].sorted { $0.key < $1.key }.map { id, name in
        CoreRegistryCLI(id: id, name: name, supports: CoreRegistrySupports(skill: true, agent: true, hook: true, rule: true, logs: true, limits: true))
    }

    // The other pages' sources answer empty, so the sidebar reads zeros rather than Unmeasurable.
    func inventoryRead() async throws -> CoreInventorySnapshot { CoreInventorySnapshot(items: [], hooks: [], problems: [], events: [:], roots: [:]) }
    func usageScan(progress: (@Sendable (CoreUsageProgress) -> Void)?) async throws -> CoreUsageResult {
        let cli = CoreCLITotals(skill: [:], agent: [:], hook: [:])
        let window = CoreLogWindow(files: 0, oldest: nil, newest: nil)
        return CoreUsageResult(totals: CoreUsageTotals(claude: cli, codex: cli), sessions: CoreUsageSessions(claude: 0, codex: 0),
                               windows: CoreUsageWindows(claude: window, codex: window), files: 0)
    }
    func loadoutRows() async throws -> CoreLoadoutRows {
        CoreLoadoutRows(usage: .ready, items: [], hooks: [], problems: [], events: [:], roots: ["claude": "~/.claude"], countsByScope: [:],
                        rowFlags: [:])
    }
    func activityRead() async throws -> CoreActivityReport { Self.noActivity }
    func activitySubscribe() -> AsyncThrowingStream<CoreActivityReport, Error> { AsyncThrowingStream { $0.yield(Self.noActivity) } }
    private static let noActivity = CoreActivityReport(sessions: [], failures: [], files: [], unmeasurable: [], stats: CoreActivityStats(logs: 0, truncated: 0))
    func journalHistory() async throws -> CoreJournalHistory { CoreJournalHistory(entries: []) }
    func limitsRead() async throws -> CoreLimitsResult { CoreLimitsResult(limits: []) }
    func findingsKept() async throws -> CoreKeptFindings { CoreKeptFindings(kept: []) }

    func rulesSnapshot(scope: CoreRuleScope, dir: String?, refreshProjects: Bool) async throws -> CoreRulesSnapshot {
        if scenario == .scanning { try await Task.sleep(for: .seconds(3600)) }
        if scenario == .failed { throw CoreError("The core could not read ~/.claude/settings.json.", status: 500) }
        let file = FrameScope(scope: scope, dir: dir)
        if scenario == .stale, file == .global {
            let count = lock.withLock { () -> Int in
                reads += 1
                return reads
            }
            if count > 1 { throw CoreError("The core stopped before it answered.", status: 500) }
        }
        let texts = Self.rules(file)
        let rules = texts.map { Self.rule($0.text, verdict: $0.verdict, file: file) }
        let invalid = scenario == .problem && file == .global
        return CoreRulesSnapshot(
            projectDirs: Self.projects.map(\.dir), globalRuleCount: Self.rules(.global).count, scope: scope, dir: dir,
            fileLabel: file == .global ? "~/.claude/settings.json" : ".claude/settings\(scope == .local ? ".local" : "").json",
            exists: file == .global || !texts.isEmpty,
            problems: invalid ? ["~/.claude/settings.json is not valid JSON (line 14). Fix it in an editor; SpaceVibe changes nothing until then."] : [],
            rules: invalid ? [] : rules, grid: invalid ? [] : Self.grid(rules, file: file), codex: Self.codex,
            notReadable: invalid, globalNotReadable: invalid)
    }

    func rulesPreview(scope: CoreRuleScope, dir: String?, capability: CoreCapability, verdict: CoreVerdict) async throws -> CoreCapabilityPreview {
        let file = FrameScope(scope: scope, dir: dir)
        let current = Self.states(file)[capability] ?? CoreCapabilityState.none
        let own = Self.grid(Self.rules(file).map { Self.rule($0.text, verdict: $0.verdict, file: file) }, file: file)
            .first { $0.capability == capability }?.rules.map { CoreVerdictRule(verdict: $0.verdict, rule: $0.rule) } ?? []
        let writes = own.isEmpty ? [CoreVerdictRule(verdict: verdict, rule: Self.bare[capability] ?? "Bash")]
            : own.map { CoreVerdictRule(verdict: verdict, rule: $0.rule) }
        return CoreCapabilityPreview(capability: capability, verdict: verdict, scopeLabel: "~/.claude/settings.json", current: current,
                                     resulting: CoreCapabilityState(rawValue: verdict.rawValue) ?? .mixed, replaces: own, writes: writes)
    }

    func rulesCheck(rule: String) async throws -> CoreRuleCheck {
        if scenario == .slow { try await Task.sleep(for: .seconds(3600)) }
        return rule.contains("(") && !rule.hasSuffix(")")
            ? CoreRuleCheck(valid: false, message: "That rule has an opening parenthesis without a closing one.") : CoreRuleCheck(valid: true, message: nil)
    }

    // MARK: Writes

    private func entry(_ label: String) throws -> CoreEntryResult {
        if scenario == .refused { throw CoreError(Self.refusal, status: 409) }
        return CoreEntryResult(entry: CoreJournalEntry(id: "shot-1", at: "2026-11-21T10:00:00.000Z", label: label, undone: false, count: 1))
    }

    func rulesSetCapability(scope: CoreRuleScope, dir: String?, capability: CoreCapability, verdict: CoreVerdict) async throws -> CoreSetCapabilityResult {
        if scenario == .slow { try await Task.sleep(for: .seconds(3600)) }
        return CoreSetCapabilityResult(entry: try entry("Set \(capability.rawValue)").entry)
    }

    func rulesAdd(scope: CoreRuleScope, dir: String?, verdict: CoreVerdict, rule: String) async throws -> CoreEntryResult {
        if Self.rules(FrameScope(scope: scope, dir: dir)).contains(where: { $0.text == rule }) {
            throw CoreError("\(rule) is already in this file. Change its verdict instead.", status: 409)
        }
        return try entry("Added \(rule)")
    }

    func rulesChangeVerdict(scope: CoreRuleScope, dir: String?, rule: String, from: CoreVerdict, to: CoreVerdict) async throws -> CoreEntryResult {
        try entry("Changed \(rule)")
    }

    func rulesChangeVerdicts(scope: CoreRuleScope, dir: String?, to: CoreVerdict, rules: [CoreRuleMove]) async throws -> CoreEntryResult {
        try entry("Changed \(rules.count) rules")
    }

    func rulesRemoveMany(scope: CoreRuleScope, dir: String?, ids: [String]) async throws -> CoreEntryResult { try entry("Removed rules") }
    func rulesRemove(scope: CoreRuleScope, dir: String?, verdict: CoreVerdict, rule: String) async throws -> CoreEntryResult { throw refuse("rules.remove") }
    func activityStop(cli: CoreCLI, id: String) async throws -> CoreStopResult { throw refuse("activity.stop") }
    func loadoutCopyToOther(id: String) async throws -> CoreEntryResult { throw refuse("loadout.copyToOther") }
    func loadoutRemoveItem(id: String) async throws -> CoreEntryResult { throw refuse("loadout.removeItem") }
    func loadoutRemoveDeadHooks(cli: CoreCLI) async throws -> CoreEntryResult { throw refuse("loadout.removeDeadHooks") }
    func loadoutCopyTo(id: String, targets: [String]) async throws -> CoreCopyToResult { throw refuse("loadout.copyTo") }
    func loadoutRemoveFrom(id: String, clis: [String]) async throws -> CoreRemoveFromResult { throw refuse("loadout.removeFrom") }
    func loadoutRemoveMany(ids: [String]) async throws -> CoreRemoveManyResult { throw refuse("loadout.removeMany") }
    func journalUndo(id: String) async throws -> CoreUndoResult { throw refuse("journal.undo") }
    func findingsKeep(id: String) async throws -> CoreEntryResult { throw refuse("findings.keep") }
    func findingsUnkeep(id: String) async throws -> CoreEntryResult { throw refuse("findings.unkeep") }

    // MARK: Data

    static let projects = ["spacevibe-academy", "spacevibe-api", "spacevibe-bench"].map {
        RulesProject(dir: "/Users/sample/Development/\($0)", name: $0)
    }

    static func dir(_ name: String) -> String { "/Users/sample/Development/\(name)" }

    /// The mock's FILES, in file order.
    static func rules(_ file: FrameScope) -> [(verdict: CoreVerdict, text: String)] {
        let name = file.dir.map { ($0 as NSString).lastPathComponent }
        switch (name, file.scope) {
        case (nil, _):
            return [(.allow, "Read(*)"), (.allow, "Bash(git status:*)"), (.allow, "Bash(git diff:*)"), (.allow, "Bash(pnpm run:*)"),
                    (.allow, "Bash(node:*)"), (.allow, "WebFetch(domain:github.com)"), (.ask, "Bash(git push:*)"), (.ask, "Bash(vercel:*)"),
                    (.deny, "Bash(rm -rf:*)"), (.deny, "Read(.env*)"), (.deny, "Edit(~/.ssh/**)")]
        case ("spacevibe-bench", .project): return [(.allow, "Bash(pnpm tsc:*)"), (.allow, "Bash(pnpm test:*)")]
        case ("spacevibe-api", .project): return [(.deny, "Bash(prisma migrate reset:*)")]
        case ("spacevibe-academy", .project):
            return [(.allow, "Read"), (.allow, "Edit"), (.ask, "Bash"), (.ask, "WebFetch"), (.ask, "WebSearch"), (.deny, "Bash(git push *)")]
        case ("spacevibe-academy", .local): return [(.allow, "Bash(pnpm dev)")]
        default: return []
        }
    }

    static func rule(_ text: String, verdict: CoreVerdict, file: FrameScope) -> CoreRule {
        let open = text.firstIndex(of: "(")
        let tool = open.map { String(text[..<$0]) } ?? text
        let specifier = open.map { String(text[text.index(after: $0)..<text.index(before: text.endIndex)]) }
        let wide = (specifier == nil || specifier == "*")
            && ["Bash", "Read", "Edit", "Write", "MultiEdit", "NotebookEdit", "WebFetch", "WebSearch"].contains(tool)
        return CoreRule(id: "\(file.scope.rawValue):\(verdict.rawValue):\(text)", scope: file.scope, dir: file.dir,
                        file: file.scope == .local ? "settings.local.json" : "settings.json",
                        verdict: verdict, rule: text, tool: tool, specifier: specifier, wide: wide)
    }

    private static let bare: [CoreCapability: String] = [.read: "Read", .edit: "Edit", .run: "Bash", .network: "WebFetch", .secrets: "Read(./.env)"]
    private static let labels: [CoreCapability: String] = [
        .read: "Read files", .edit: "Edit files", .run: "Run commands", .network: "Network", .push: "Push and deploy", .secrets: "Secrets (.env)",
    ]

    /// The engine's golden values for the two files the mock draws (mock F-E1); the others follow from their rules.
    static func states(_ file: FrameScope) -> [CoreCapability: CoreCapabilityState] {
        if file == .global { return [.read: .allow, .edit: .mixed, .run: .mixed, .network: .mixed, .push: .ask, .secrets: .deny] }
        if file == .shared(dir("spacevibe-academy")) {
            return [.read: .allow, .edit: .allow, .run: .ask, .network: .ask, .push: .deny, .secrets: .allow]
        }
        return [:]
    }

    /// The cells with their rules placed as the engine places them (`grid.go`, simplified to these sets).
    static func grid(_ rules: [CoreRule], file: FrameScope) -> [CoreCapabilityCell] {
        let states = states(file)
        return CoreCapability.allCases.map { capability in
            let placed = rules.filter { place($0).contains(capability) }
            let verdicts = Set(placed.map(\.verdict))
            let derived: CoreCapabilityState = placed.isEmpty ? .none : verdicts.count == 1 ? CoreCapabilityState(rawValue: verdicts.first!.rawValue) ?? .mixed : .mixed
            let state = states[capability] ?? derived
            return CoreCapabilityCell(capability: capability, label: labels[capability] ?? capability.rawValue, state: state,
                                      editable: state != .mixed, rules: placed)
        }
    }

    private static func place(_ rule: CoreRule) -> [CoreCapability] {
        let spec = rule.specifier ?? ""
        switch rule.tool {
        case "Read": return rule.wide == true ? [.read, .secrets] : spec.contains(".env") ? [.secrets] : [.read]
        case "Edit", "Write", "MultiEdit": return [.edit]
        case "Bash": return rule.wide == true ? [.run, .push] : spec.hasPrefix("git push") ? [.push] : [.run]
        case "WebFetch", "WebSearch": return [.network]
        default: return []
        }
    }

    static let codex = CoreCodexPermissions(
        present: true, model: .legacy, unrestricted: false, warnings: [], approvalPolicy: .mode("on-request"), sandboxMode: "workspace-write",
        sandboxWorkspaceWrite: CoreWorkspaceWrite(networkAccess: false, writableRoots: []), defaultPermissions: nil, approvalsReviewer: nil,
        profiles: [], projects: projects.map { CoreCodexProject(path: $0.dir, trustLevel: "trusted") },
        rules: CoreCodexRulesSummary(files: 1, allow: 0, prompt: 1, forbidden: 0, other: 0, unreadable: 0, folderNotReadable: false),
        notReadable: false, skippedLines: 0)
}
