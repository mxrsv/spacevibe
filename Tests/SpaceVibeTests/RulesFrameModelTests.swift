import Foundation
import Testing
@testable import SpaceVibe

/// The Rules page model of the dark mock (`pages/rules.mjs`): the hero row's figures, one row per Claude Code rule file and the
/// read-only agents under them, the pills and the agent pick, the selected file's panel, the idle panel's wide allows, the
/// read states, and the other agents read only in their own terms. Pure: built from snapshots, no store.
@Suite("Rules frame model")
struct RulesFrameModelTests {
    typealias D = FrameTestData

    static let dir = "/p/payments-web"
    static let shared = FrameScope.shared(dir), local = FrameScope.local(dir)

    private func snapshot(global: [CoreRule], shared: [CoreRule]? = nil, local: [CoreRule]? = nil, projects: [String] = [dir],
                          grid: [CoreCapabilityCell] = [], codex: CoreCodexPermissions = D.codex, registry: [CoreRegistryCLI] = D.registry,
                          problems: [String] = []) -> FrameSnapshot {
        var snap = D.snapshot(D.loadout(), registry: registry)
        var g = D.rules(global, projects: projects)
        g.grid = grid
        g.codex = codex
        g.problems = problems
        snap.rules = [.global: g]
        if let shared { snap.rules[Self.shared] = D.rules(shared, file: Self.shared, projects: projects) }
        if let local { snap.rules[Self.local] = D.rules(local, file: Self.local, projects: projects) }
        return snap
    }

    private func model(_ snap: FrameSnapshot, selection: String? = "global", view: RulesViewState = RulesViewState(),
                       states: [FrameSource: FrameSourceState] = [:], query: String = "") -> RulesListModel {
        let world = FrameWorld(snapshot: snap, now: D.now)
        let loading = Set(states.filter { $0.value == .loading }.keys)
        let failed = Set(states.filter { if case .failed = $0.value { true } else { false } }.keys)
        return RulesListModel(world: world, states: states, selection: selection, view: view,
                              figure: world.figure(for: .rules, loading: loading, failed: failed), query: FrameSearchQuery(query))
    }

    private var three: FrameSnapshot {
        snapshot(global: [D.rule("Read(*)", wide: true), D.rule("Bash(git status:*)"), D.rule("Bash(git push:*)", verdict: .ask),
                          D.rule("Edit(~/.ssh/**)", verdict: .deny)],
                 shared: [D.rule("Read", file: Self.shared, wide: true), D.rule("Edit", file: Self.shared, wide: true),
                          D.rule("Bash", verdict: .ask, file: Self.shared, wide: true)],
                 local: [D.rule("Bash(pnpm dev)", file: Self.local)])
    }

    @Test("the hero counts every file's wide allows and says which tools they open; the sidebar reads the same figure")
    func hero() {
        let list = model(three)
        #expect(list.figures.wide == 3)
        #expect(list.figures.wideWhere == "Read in 2 files \u{00B7} Edit in 1")
        let world = FrameWorld(snapshot: three, now: D.now)
        #expect(FrameSidebarValue(figure: world.figure(for: .rules, loading: [], failed: []), page: .rules).text == "3")
        #expect(RulesListModel.wideWhere([]) == "No rule opens a whole tool")
    }

    @Test("the tiles: every rule with its asks and denies, the files by kind, Codex's command rules")
    func tiles() {
        var codex = RulesFrameModelTests.codex
        codex.rules = CoreCodexRulesSummary(files: 1, allow: 0, prompt: 1, forbidden: 0, other: 0, unreadable: 0, folderNotReadable: false)
        var snap = three
        snap.rules[.global]?.codex = codex
        let figures = model(snap).figures
        #expect(figures.rules == 8 && figures.askDeny == "2 ask \u{00B7} 1 deny")
        #expect(figures.files == 3 && figures.filesSplit == "1 global \u{00B7} 2 project")
        #expect(figures.codexRules == 1 && figures.hasCodex)
        var unread = codex
        unread.notReadable = true
        snap.rules[.global]?.codex = unread
        #expect(model(snap).figures.codexRules == nil, "an unreadable Codex reading is not counted as none")
    }

    @Test("a bare MCP tool name is never a wide allow, and a wide deny is not one either (mock D18)")
    func honesty() {
        let list = model(snapshot(global: [D.rule("mcp__github__create_issue"), D.rule("Bash", verdict: .deny, wide: true)]))
        #expect(list.rows.allSatisfy { !$0.isWideAllow } && list.figures.wide == 0 && list.wideAllows.isEmpty)
    }

    @Test("one row per file: Global first, then each project's files that exist; counts by verdict and wide allows")
    func files() {
        var snap = three
        snap.rules[Self.local]?.exists = false
        snap.rules[Self.local]?.rules = []
        let list = model(snap)
        #expect(list.files.map(\.id) == ["global", "project:\(Self.dir)"], "a project file that does not exist is not listed")
        let shared = list.files[1]
        #expect(shared.name == "payments-web" && shared.scopeWord == "shared" && shared.fileName == "payments-web/.claude/settings.json")
        #expect(shared.total == 3 && shared.count(.allow) == 2 && shared.count(.ask) == 1 && shared.count(.deny) == 0 && shared.wide == 2)
        #expect(RulesRowWording.spoken(shared) == "payments-web, shared, 3 rules, 2 allow, 1 ask, 0 deny, 2 wide allows")
        #expect(RulesFileRow.file(id: shared.id) == Self.shared && RulesFileRow.file(id: "local:/a") == .local("/a"))
        #expect(RulesFileRow.file(id: "cli:codex") == nil && RulesFileRow.file(id: nil) == nil)
    }

    @Test("a file that cannot be read stays listed with unknown counts, and nothing on it is written")
    func unreadableFile() {
        var snap = three
        snap.rules[Self.shared]?.notReadable = true
        snap.rules[Self.shared]?.rules = []
        let list = model(snap, selection: RulesFileRow.id(Self.shared))
        let file = list.files[1]
        #expect(file.total == nil && file.count(.allow) == nil && RuleFileRowColumns.figure(file.total) == "\u{2013}")
        #expect(file.problem != nil && !list.isWritable && !list.canSelect)
        #expect(RulesPanelFacts.stats(file).map(\.figure) == ["\u{2013}", "0", "\u{2013} \u{00B7} \u{2013} \u{00B7} \u{2013}"])
    }

    @Test("a global file that does not parse: its problem, nothing writable, no cell editable")
    func problem() {
        let cell = CoreCapabilityCell(capability: .run, label: "Run commands", state: .allow, editable: true, rules: [D.rule("Bash", wide: true)])
        let list = model(snapshot(global: [D.rule("Bash", wide: true)], grid: [cell], problems: ["~/.claude/settings.json is not valid JSON."]))
        #expect(list.shown?.problem == "~/.claude/settings.json is not valid JSON.")
        #expect(!list.isWritable && list.capabilities.allSatisfy { !$0.isEditable })
    }

    @Test("the pills count files; each keeps its kind; the agent pick keeps the files or the read-only row")
    func filters() {
        let list = model(three)
        #expect(RulesFileFilter.allCases.map(list.filterCount) == [3, 2, 1, 1, 1])
        var view = RulesViewState()
        view.filter = .wide
        #expect(model(three, view: view).visibleFiles.map(\.id) == ["global", "project:\(Self.dir)"])
        #expect(model(three, view: view).visibleReadOnly.isEmpty, "a file pill hides the read-only agents")
        view = RulesViewState()
        #expect(model(three, view: view).visibleIDs == ["global", "project:\(Self.dir)", "local:\(Self.dir)", "cli:codex"])
        view.cli = "codex"
        let codex = model(three, view: view)
        #expect(codex.visibleIDs == ["cli:codex"] && codex.agentTitle == "Codex")
        view.cli = "claude"
        #expect(model(three, view: view).visibleReadOnly.isEmpty && model(three, view: view).agentTitle == "Claude")
    }

    @Test("the search keeps the files holding a matching rule, and the panel's rows that match")
    func search() {
        let list = model(three, selection: "global", query: "ssh")
        #expect(list.visibleFiles.map(\.id) == ["global"] && list.rows.map(\.rule.rule) == ["Edit(~/.ssh/**)"])
        let miss = model(three, query: "zzz")
        #expect(miss.isSearchMiss && miss.visibleIDs.isEmpty)
    }

    @Test("the panel follows the selection: a file, a read-only agent, or the idle wide allows")
    func selection() {
        let shared = model(three, selection: RulesFileRow.id(Self.shared))
        #expect(shared.shown?.file == Self.shared && shared.file == Self.shared && shared.fileName == "payments-web/.claude/settings.json")
        #expect(shared.rows.map(\.id) == ["project:\(Self.dir):Read", "project:\(Self.dir):Edit", "project:\(Self.dir):Bash"])
        #expect(RulesPanelFacts.subLine(shared.files[1]) == "Rules \u{00B7} shared \u{00B7} .claude/settings.json")
        #expect(RulesPanelFacts.subLine(shared.files[0]) == "Rules \u{00B7} all projects \u{00B7} ~/.claude/settings.json")
        #expect(RulesPanelFacts.stats(shared.files[1]).map(\.figure) == ["3", "2", "2 \u{00B7} 1 \u{00B7} 0"])
        let codex = model(three, selection: "cli:codex")
        #expect(codex.shown == nil && codex.shownReadOnly?.name == "Codex" && codex.removal.isEmpty)
        let idle = model(three, selection: nil)
        #expect(idle.shown == nil && idle.wideAllows.map { "\($0.rule.rule.rule) \($0.file.label)" }
            == ["Read(*) Global", "Read payments-web \u{00B7} shared", "Edit payments-web \u{00B7} shared"])
    }

    @Test("select mode: only ticked rules of the file shown are removed; out of select mode nothing is")
    func ticks() {
        var view = RulesViewState()
        view.ticked = ["global::Read(*)", "global::Bash(git push:*)", "project:\(Self.dir):Read"]
        #expect(model(three, view: view).removal.isEmpty, "ticks count only in select mode")
        view.isSelecting = true
        let list = model(three, view: view)
        #expect(list.removal.map(\.rule) == ["Read(*)", "Bash(git push:*)"] && list.canSelect)
    }

    @Test("read states: loading until the global file answers, the failed card when it fails first, stale after")
    func states() {
        var snap = three
        snap.rules = [:]
        #expect(model(snap, states: [.rules(.global): .loading]).phase == .loading)
        let failed = model(snap, states: [.rules(.global): .failed("no")])
        #expect(failed.phase == .failed("no") && failed.files.isEmpty && failed.figures.rules == nil)
    }

    @Test("capabilities: the short word, Mixed locked, and the unlock mark where a wide allow of another tool opens the cell")
    func capabilities() {
        let secrets = CoreCapabilityCell(capability: .secrets, label: "Secrets (.env)", state: .allow, editable: true, rules: [D.rule("Read", wide: true)])
        let read = CoreCapabilityCell(capability: .read, label: "Read files", state: .allow, editable: true, rules: [D.rule("Read", wide: true)])
        let run = CoreCapabilityCell(capability: .run, label: "Run commands", state: .mixed, editable: false, rules: [])
        let rows = model(snapshot(global: [D.rule("Read", wide: true)], grid: [secrets, read, run])).capabilities
        #expect(rows.map(\.shortLabel) == ["Secrets", "Read", "Run"])
        #expect(rows[0].openedBy == "Opened by the wide allow Read" && rows[1].openedBy == nil)
        #expect(rows[2].isMixed && !rows[2].isEditable && rows[2].selection == nil)
    }

    @Test("the card foot names the agents the core reports with no rules support")
    func unsupported() {
        let none = CoreRegistrySupports(skill: true, agent: true, hook: false, rule: false, logs: true, limits: false)
        let registry = D.registry + [D.cli("cursor", supports: none), D.cli("opencode", supports: none)]
        #expect(model(snapshot(global: [], registry: registry)).unsupportedLine == "Cursor and Opencode: rules not supported yet")
        #expect(model(snapshot(global: [])).unsupportedLine == nil)
    }

    @Test("a reported agent with rules but no reading is listed read only, Unmeasurable, never a stance")
    func otherAgent() {
        let list = model(snapshot(global: [], registry: D.registry + [D.cli("cli2")]))
        let other = try! #require(list.readOnly.first { $0.page.cli.id == "cli2" })
        #expect(other.page.hero == .unmeasurable && other.page.facts.isEmpty && other.page.source == nil)
    }

    static let codex = CoreCodexPermissions(
        present: true, model: .legacy, unrestricted: false, warnings: [], approvalPolicy: .mode("on-request"), sandboxMode: "workspace-write",
        sandboxWorkspaceWrite: CoreWorkspaceWrite(networkAccess: false, writableRoots: []), defaultPermissions: nil, approvalsReviewer: nil,
        profiles: [], projects: [CoreCodexProject(path: "/a", trustLevel: "trusted"), CoreCodexProject(path: "/b", trustLevel: nil)],
        rules: CoreCodexRulesSummary(files: 1, allow: 3, prompt: 1, forbidden: 0, other: 0, unreadable: 0, folderNotReadable: false),
        notReadable: false, skippedLines: 0)

    @Test("Codex in its own terms: the settings as Codex names them, its approval and sandbox words in monospace")
    func codexPage() {
        let list = model(snapshot(global: [], codex: Self.codex), selection: "cli:codex")
        let page = try! #require(list.shownReadOnly).page
        #expect(page.facts.map(\.key) == ["Approval policy", "Sandbox", "Network access", "Trusted projects", "Command rules"])
        #expect(page.facts.map(\.value) == ["on-request", "workspace-write", "off", "1", "3 allow \u{00B7} 1 prompt \u{00B7} 0 forbidden"])
        #expect(page.source == "Read from ~/.codex/config.toml. Shown only, never edited.")
        #expect(RulesPanelFacts.isCode("Sandbox") && !RulesPanelFacts.isCode("Network access"))
    }

    @Test("Codex unreadable: Unmeasurable with the band; a secret-looking value is never shown")
    func codexUnreadable() {
        var unreadable = Self.codex
        unreadable.notReadable = true
        let page = RulesReadOnlyPage.of(D.registry[1], global: snapshot(global: [], codex: unreadable).rules[.global], state: .ready)
        #expect(page.hero == .unmeasurable && page.banner?.title == "Codex settings could not be read" && page.line == "Unmeasurable")
        var secret = Self.codex
        secret.sandboxMode = "sk-live-1234567890abcdefXYZ"
        let shown = RulesReadOnlyPage.of(D.registry[1], global: snapshot(global: [], codex: secret).rules[.global], state: .ready)
        #expect(shown.hero == .value(CodexWording.hiddenText, unit: nil))
    }

    @Test("approval phrases follow Codex's AskForApproval")
    func approvalPhrases() {
        #expect(RulesReadOnlyPage.approvalPhrase("on-failure") == "asks on request")
        #expect(RulesReadOnlyPage.approvalPhrase("never") == "never asks")
        #expect(RulesReadOnlyPage.approvalPhrase(nil) == "approval not set")
    }

    @Test("the global file's path for Reveal in Finder comes from Claude Code's root; a project's from its folder")
    func revealPath() {
        let list = model(three)
        #expect(RulesPanelFacts.path(list.files[0], roots: ["claude": "/r/.claude"]) == "/r/.claude/settings.json")
        #expect(RulesPanelFacts.path(list.files[0], roots: [:]) == nil)
        #expect(RulesPanelFacts.path(list.files[2], roots: [:]) == "\(Self.dir)/.claude/settings.local.json")
    }
}

/// The capability preview's words (`rules.preview`, which writes nothing) and the blocks the page added.
@Suite("Rules preview wording")
struct RulesPreviewWordingTests {
    typealias D = FrameTestData

    private func row(_ capability: CoreCapability, label: String, state: CoreCapabilityState, rules: [CoreRule]) -> RulesCapabilityRow {
        RulesCapabilityRow(cell: CoreCapabilityCell(capability: capability, label: label, state: state, editable: true, rules: rules), isEditable: true)
    }

    private func preview(_ capability: CoreCapability, _ verdict: CoreVerdict, resulting: CoreCapabilityState,
                         replaces: [CoreVerdictRule], writes: [CoreVerdictRule]) -> CoreCapabilityPreview {
        CoreCapabilityPreview(capability: capability, verdict: verdict, scopeLabel: "~/.claude/settings.json", current: .ask,
                              resulting: resulting, replaces: replaces, writes: writes)
    }

    @Test("a change names the rules, the file, and that path and command rules stay")
    func change() {
        let push = row(.push, label: "Push and deploy", state: .ask, rules: [D.rule("Bash(git push:*)", verdict: .ask)])
        let text = RulesPreviewText(row: push, preview: preview(.push, .deny, resulting: .deny,
                                                                replaces: [CoreVerdictRule(verdict: .ask, rule: "Bash(git push:*)")],
                                                                writes: [CoreVerdictRule(verdict: .deny, rule: "Bash(git push:*)")]),
                                    fileName: "~/.claude/settings.json")
        #expect(text.title == "Push and deploy \u{2192} Deny")
        #expect(text.what == "Changes Bash(git push:*) to Deny in ~/.claude/settings.json. Path and command rules stay.")
        #expect(text.warning == nil && !text.isNothing && text.confirmTitle == "Change to Deny")
        #expect(text.doneLabel == "Push and deploy: Bash(git push:*) now Deny in ~/.claude/settings.json")
    }

    @Test("an empty cell adds its bare rule; the cell still reading Mixed names the rule that keeps it so")
    func addAndMixed() {
        let run = row(.run, label: "Run commands", state: .none, rules: [D.rule("Bash(rm -rf:*)", verdict: .deny)])
        let text = RulesPreviewText(row: run, preview: preview(.run, .allow, resulting: .mixed, replaces: [],
                                                               writes: [CoreVerdictRule(verdict: .allow, rule: "Bash")]),
                                    fileName: "f")
        #expect(text.what == "Adds Bash as Allow in f. Path and command rules stay.")
        #expect(text.warning == "The cell will read Mixed, because Bash(rm -rf:*) (deny) still applies.")
        // The rules and the file are code (mono), the words are not (the mock's `capPreview` spans).
        #expect(text.whatSpans.filter(\.isCode).map(\.text) == ["Bash", "f"])
        #expect(text.warningSpans?.filter(\.isCode).map(\.text) == ["Bash(rm -rf:*)"])
    }

    @Test("a preview naming several rules sets each in mono, joined by plain commas")
    func previewSpans() {
        #expect(InlineCodeText.codeList(["A", "B"]) == [.code("A"), .words(", "), .code("B")])
        #expect(InlineCodeText.plain([.words("Changes "), .code("A")]) == "Changes A")
    }

    @Test("a same-value press is Nothing to change, and the button is disabled")
    func nothing() {
        let push = row(.push, label: "Push and deploy", state: .ask, rules: [D.rule("Bash(git push:*)", verdict: .ask)])
        let same = [CoreVerdictRule(verdict: .ask, rule: "Bash(git push:*)")]
        let text = RulesPreviewText(row: push, preview: preview(.push, .ask, resulting: .ask, replaces: same, writes: same), fileName: "f")
        #expect(text.isNothing && text.confirmTitle == "Nothing to change")
        #expect(text.what == "Nothing to change: the rules of this cell already say Ask.")
    }

    @Test("write wording and the Add Rule line before anything is written")
    func wording() {
        let rule = D.rule("Bash", wide: true)
        #expect(RulesWriteWording.changed(rule, to: .ask, in: "f") == "Changed Bash from Allow to Ask in f")
        // The mock's `removeIds` toast: what went, then the file that was edited.
        #expect(RulesWriteWording.removed([rule], from: "~/.claude/settings.json") == "Removed Rule Bash. settings.json was edited")
        #expect(RulesWriteWording.removed([rule, rule], from: "~/p/.claude/settings.local.json") == "Removed 2 Rules. settings.local.json was edited")
        #expect(RulesWriteWording.addPreview("  Bash(git log:*) ", as: .ask, to: "f") == "Writes Bash(git log:*) as Ask to f.")
        let rules = [D.rule("Read", wide: true), D.rule("Edit", wide: true), D.rule("Bash", wide: true)]
        #expect(RulesWriteWording.changedWide(Array(rules.prefix(2)), in: "f") == "Changed Read and Edit from Allow to Ask in f")
        #expect(RulesWriteWording.changedWide(rules, in: "f") == "Changed 3 wide allows from Allow to Ask in f")
    }

    @Test("blocks: the dial's words and the field's refusal hint")
    func blocks() {
        #expect(CoreVerdict.allCases.map(PermissionDial.title) == ["Allow", "Ask", "Deny"])
        #expect(PermissionDial.spoken(label: "Network", selection: nil) == "Network, not set")
        #expect(TextInputField.hint("Already there.") == "Not taken: Already there." && TextInputField.hint(nil).isEmpty)
    }
}
