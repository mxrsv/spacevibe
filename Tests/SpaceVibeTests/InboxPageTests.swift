import Foundation
import Testing
@testable import SpaceVibe

/// The Inbox page (RB-R1; RD3, RD-R4, RD26, RD-A9, RD30, RD36, RD40, RD41): what each RD-R13 state shows, that the hero counts
/// the rows shown, which actions each finding offers, and that removals ask only for a shared file.
@Suite("Inbox page")
struct InboxPageTests {
    typealias S = InboxSynthetic
    typealias D = FrameTestData

    private func page(_ state: S.State, clis: Int = 2, ticked: Set<String> = [], showsKept: Bool = false,
                      hasHost: @escaping (Int) -> Bool = { _ in true }) -> (InboxPage, FrameWorld) {
        let world = S.world(state, clis: clis)
        let figure = world.figure(for: .inbox, loading: [], failed: [])
        return (InboxPage(world: world, figure: figure, ticked: ticked, showsKept: showsKept, hasHost: hasHost, now: S.now), world)
    }

    private func row(_ page: InboxPage, _ id: String) -> InboxRowModel? { page.row(id) }

    // MARK: Hero and groups

    @Test("the hero counts the rows shown, the same figure as the sidebar, at every state and CLI count", arguments: [2, 10])
    func heroEqualsRows(clis: Int) {
        for state in S.State.allCases where state != .scanning {
            let (page, world) = page(state, clis: clis)
            guard case .count(let n, _) = world.figure(for: .inbox, loading: [], failed: []) else {
                Issue.record("\(state): no count")
                continue
            }
            #expect(page.rows.count == n, "\(state) at \(clis) CLIs")
            if n == 0 { #expect(page.hero == .clear("Clear")) } else { #expect(page.hero == .value(NumberWording.count(n), unit: nil)) }
        }
    }

    @Test("groups by job in page order, severity once at the head, Select N Suggested on Clean up only")
    func groups() {
        let (page, _) = page(.normal)
        #expect(page.groups.map(\.job) == [.cleanUp, .balance, .control, .watch], "Claude Code and Codex pinned, as the mock")
        #expect(page.groups.map(\.severity) == [.critical, .none, .attention, .attention])
        let clean = page.groups[0]
        #expect(clean.suggested == clean.rows.map(\.id) && !clean.suggested.isEmpty)
        let rest = page.groups.dropFirst().allSatisfy { $0.suggested.isEmpty }
        #expect(rest)
        #expect(page.heroLabel == "need you")
        let balance = page.groups[1].rows.first
        #expect(balance?.title == "test-runner" && balance?.evidence == "Missing in Codex")
        #expect(balance?.actions == [.keep, .addTo(cli: "codex", title: "Add to Codex")])
        // Fewer than two pins: no Balance group and no line about it (RD61; the `balance-off-2` shot).
        let world = S.world(.normal, clis: 2, pinned: false)
        let off = InboxPage(world: world, figure: world.figure(for: .inbox, loading: [], failed: []), now: S.now)
        #expect(!off.groups.contains { $0.job == .balance })
    }

    @Test("nothing is ticked at first; Remove N selected counts ticked rows shown, ignores ticks on other rows")
    func primary() {
        let (start, _) = page(.normal)
        #expect(start.primary == .remove(count: 0))
        #expect(start.primary.title(narrow: false) == "Select rows to remove")
        #expect(start.primary.title(narrow: true) == "Select rows")
        let ids = start.groups[0].suggested
        let (ticked, _) = page(.normal, ticked: Set(ids + ["R::global:allow:Bash", "gone"]))
        #expect(ticked.ticked == ids)
        #expect(ticked.primary.title(narrow: false) == "Remove \(ids.count)", "RD52: never cut in the 196 slot")
    }

    // MARK: Rows and actions

    @Test("Clean up: Dead and Never ran, Keep then Remove; at 2 CLIs nothing is shared, so it goes at once")
    func cleanUpRows() {
        let (page, _) = page(.normal)
        let dead = row(page, "hook::h1@claude")
        #expect(dead?.glyph.icon == .prohibit && dead?.evidence == "Script file is missing" && dead?.isMono == true)
        #expect(dead?.actions == [.keep, .remove(title: "Remove from Claude Code", asks: false)])
        let never = row(page, "skill::pdf-extract")
        #expect(never?.glyph.icon == .circleDashed && never?.evidence == "Never ran" && never?.isRemovable == true)
        #expect(never?.sub == "Skill · added 41 days ago")
        #expect(never?.actions == [.keep, .remove(title: "Remove from Claude Code and Codex", asks: false)])
        #expect(row(page, "skill::code-review") == nil, "an item that ran is no finding")
    }

    @Test("a file read by several CLIs asks first, naming every reader (10 CLIs, ~/.agents/skills)")
    func sharedAsks() {
        let (page, world) = page(.normal, clis: 10)
        #expect(row(page, "skill::pdf-extract")?.actions.last == .remove(title: "Remove…", asks: true))
        let item = world.rows.first { $0.id == "skill::pdf-extract" }!
        let wording = InboxWording(world: world, now: S.now)
        #expect(wording.losers(item).map(wording.name) == ["Claude Code", "Codex", "Cursor CLI", "Amp"])
        #expect(row(page, "agent::release-captain")?.actions.last == .remove(title: "Remove from Claude Code and Codex", asks: false))
    }

    @Test("Control and Watch rows: failing Hook, whole-tool Rules in Global and a project, Window behind pace, waiting session")
    func otherRows() {
        let (page, _) = page(.normal, hasHost: { _ in false })
        let failing = row(page, "hook::h4@claude:fail")
        #expect(failing?.evidence == "2 failures in 7 days" && failing?.isRemovable == false)
        #expect(failing?.actions == [.keep, .copyCommand("pnpm prettier --write \"$CLAUDE_FILE\"")])
        let global = row(page, "R::global:allow:Bash")
        #expect(global?.sub == "Rule · Claude Code · Global" && global?.evidence == "Allows every Bash call")
        #expect(global?.actions == [.keep, .changeToAsk])
        let local = page.rows.first { $0.id.hasPrefix("R:\(S.project):") }
        #expect(local?.sub == "Rule · Claude Code · payments-web · Local")
        let window = page.rows.first { $0.id.hasPrefix("W:codex:") }
        #expect(window?.title == "Codex · 5-hour Window" && window?.sub == "Faster than time passes")
        #expect(window?.evidence.hasPrefix("77% left · resets ") == true)
        #expect(window?.actions == [.keep], "RD46: a Window finding offers Keep only, as the mock (no Show in Limits)")
        let session = row(page, "S:claude:s-waiting")
        #expect(session?.glyph == InboxRowGlyph(icon: .chatCircleDots, ink: .sessionWaiting))
        #expect(session?.sub == "Claude Code session · payments-web" && session?.evidence == "Waiting 4 min")
        #expect(session?.actions == [.keep, .terminalNotFound], "no host app: the button is disabled (RD36)")
        #expect(InboxAction.terminalNotFound.isEnabled == false && InboxAction.terminalNotFound.title == "Terminal app not found")
        let (hosted, _) = self.page(.normal)
        #expect(hosted.row("S:claude:s-waiting")?.actions.last == .showTerminal(pid: 47_812))
    }

    @Test("Keep and Stop Keeping share ⌘K, which the frame does not hold")
    func shortcuts() {
        let (page, _) = page(.normal)
        for row in page.rows {
            #expect(FrameRowAction.conflicts(in: row.actions.map { FrameRowAction(id: $0.id, title: $0.title, shortcut: $0.shortcut) {} }).isEmpty)
        }
        #expect(InboxAction.keep.shortcut == FrameShortcut("k") && InboxAction.stopKeeping.shortcut == FrameShortcut("k"))
    }

    @Test("RD46: Keep and Stop Keeping are the quiet button; the fix beside them keeps its own role")
    func quietKeep() {
        #expect(InboxAction.keep.isQuiet && InboxAction.stopKeeping.isQuiet)
        #expect(!InboxAction.changeToAsk.isQuiet && !InboxAction.remove(title: "Remove", asks: false).isQuiet)
        let quiet = FrameRowAction(id: "keep", title: "Keep", isQuiet: true) {}
        let remove = FrameRowAction(id: "remove", title: "Remove", isDestructive: true) {}
        let ask = FrameRowAction(id: "ask", title: "Change to Ask") {}
        #expect(quiet.buttonKind == .quiet && remove.buttonKind == .destructive && ask.buttonKind == .control)
    }

    @Test("RD44: the first shown row is selected on opening, and again when the search hides the selected one; none while scanning")
    @MainActor
    func firstRow() {
        let (page, _) = page(.normal)
        let router = FrameRouter()
        router.keepSelection(onPage: .inbox, among: page.order)
        #expect(router.route.selection == page.rows.first?.id && router.route.selection == "hook::h1@claude")
        router.select("R::global:allow:Bash")
        let world = S.world(.normal, clis: 2)
        let searched = InboxPage(world: world, figure: world.figure(for: .inbox, loading: [], failed: []), query: FrameSearchQuery("pdf"),
                                 now: S.now)
        router.keepSelection(onPage: .inbox, among: searched.order)
        #expect(router.route.selection == "skill::pdf-extract")
        let (scanning, _) = self.page(.scanning)
        #expect(scanning.order.isEmpty, "no list while scanning: nothing to select, the inspector stays empty")
    }

    @Test("H1: the evidence column and \"Select rows to remove\" follow the main column, not the list inside the page padding")
    @MainActor
    func evidenceWidth() {
        let chrome = FrameChrome()
        chrome.pageHasInspector = true
        chrome.setWindowWidth(1280)
        // 1280 less the sidebar and the docked inspector: 704 (Glass) and 720 (Solid), both at least the mock's 700.
        #expect(FindingRowLayout.showsEvidence(chrome: chrome, look: .glass) && FindingRowLayout.showsEvidence(chrome: chrome, look: .solid))
        chrome.setWindowWidth(1100)
        #expect(!FindingRowLayout.showsEvidence(chrome: chrome, look: .glass))
        chrome.setWindowWidth(1000)
        #expect(FindingRowLayout.showsEvidence(chrome: chrome, look: .glass), "below 1100 the overlay inspector takes no column")
    }

    // MARK: States

    @Test("Clear: nothing needs you, the sidebar shows 0, the kept finding is listed with Stop Keeping (RD-A9)")
    func clear() {
        let (page, world) = page(.empty, showsKept: true)
        #expect(page.hero == .clear("Clear") && page.heroLabel == "Nothing needs you" && page.isClear)
        #expect(page.primary == .hidden)
        #expect(FrameSidebarValue(figure: world.figure(for: .inbox, loading: [], failed: []), page: .inbox).text == "0")
        #expect(page.kept.map(\.id) == ["skill::changelog-writer"] && page.showsKept)
        #expect(page.kept[0].actions.first == .stopKeeping && !page.kept[0].isRemovable)
        #expect(page.order == ["skill::changelog-writer"])
        let (hidden, _) = self.page(.empty)
        #expect(hidden.order.isEmpty, "the arrow keys skip kept rows while they are hidden")
    }

    @Test("scanning: an ellipsis, the scanning band, no list and no button")
    func scanning() {
        let (page, _) = page(.scanning)
        #expect(page.hero == .scanning && page.banner == .scanning && !page.showsList && page.primary == .hidden)
    }

    @Test("a source that could not be read: Unmeasurable with the core's sentence, never Clear")
    func failed() {
        let world = S.world(.normal, clis: 2)
        let page = InboxPage(world: world, figure: .failed, failure: "The core could not be started.", now: S.now)
        #expect(page.hero == .unmeasurable && page.banner == .failed("The core could not be started.") && !page.isClear)
        #expect(page.banner?.title == "Unmeasurable" && page.primary == .hidden)
    }

    @Test("an unreadable Codex folder: the band names the folder, the list still shows")
    func unreadable() {
        let (page, _) = page(.error)
        #expect(page.banner == .unreadable(names: ["Codex"], paths: ["~/.codex"]))
        #expect(page.banner?.title == "Codex folder could not be read")
        #expect(page.banner?.detail == "~/.codex could not be read, so every Codex figure is Unmeasurable here, not zero.")
        #expect(page.showsList)
    }

    @Test("worst case: over the limit is critical, long names stay whole in the model")
    func worst() {
        let (page, world) = page(.worst, clis: 10)
        let window = page.rows.first { $0.id.hasPrefix("W:codex:") }
        #expect(window?.sub == "Over the limit")
        #expect(page.groups.first { $0.job == .watch }?.severity == .critical)
        #expect(page.rows.contains { $0.title.hasPrefix(S.longName) })
        let pace = world.windows.first { $0.cli == "codex" }!
        #expect(InboxInspectorFacts.window(pace, entry: nil, now: S.now).first == InspectorFact(key: "Left", value: "0% · over by 4.5%"))
    }

    // MARK: Model rules

    @Test("D25: a dead Hook only Codex holds is a Hooks fact, never an Inbox finding, never suggested")
    func codexOnlyHook() {
        var codexHook = D.hook("cx", command: "~/.codex/hooks/x.sh", dead: true, cells: ["claude": .missing, "codex": D.runs(0)])
        codexHook.cli = .codex
        let claudeHook = D.hook("cl", command: "~/.claude/hooks/y.sh", dead: true, cells: ["claude": D.runs(0), "codex": .missing])
        let world = FrameWorld(snapshot: D.snapshot(D.loadout(hooks: [codexHook, claudeHook])), now: D.now)
        #expect(world.deadHooks.count == 2)
        #expect(world.findings.map(\.id) == ["hook::cl@claude"])
        #expect(world.suggested == ["hook::cl@claude"])
        #expect(InboxWording.removableMembers(world.rows) == ["claude:hook:cl"])
    }

    @Test("Balance: the most-used item missing in a pinned CLI, Add to it; none with fewer than two pins")
    func balance() {
        let item = D.item("deploy", cells: ["claude": D.sessions(9), "codex": .missing])
        var facts = FrameFacts()
        facts.findings.pinned = ["claude", "codex"]
        let world = FrameWorld(snapshot: D.snapshot(D.loadout([item])), facts: facts, now: D.now)
        let page = InboxPage(world: world, figure: world.figure(for: .inbox, loading: [], failed: []), now: D.now)
        let balance = page.groups.first { $0.job == .balance }
        #expect(balance?.severity == GroupSeverity.none && balance?.suggested.isEmpty == true)
        #expect(balance?.rows.first?.actions == [.keep, .addTo(cli: "codex", title: "Add to Codex")])
        #expect(balance?.rows.first?.evidence == "Missing in Codex" && balance?.rows.first?.sub == "Skill · ran in 9 sessions")
    }

    @Test("wording helpers")
    func wording() {
        #expect(InboxWording.percent(77) == "77%" && InboxWording.percent(4.5) == "4.5%")
        #expect(InboxWording.settingsFile(.global) == "~/.claude/settings.json")
        #expect(InboxWording.settingsFile(.local("/p/web")) == "/p/web/.claude/settings.local.json")
        #expect(InboxWording.place(.shared("/p/web")) == "web · Shared")
        #expect(FindingRowLayout.showsEvidence(listWidth: 700) && !FindingRowLayout.showsEvidence(listWidth: 699))
        #expect(SkeletonRows.share(0) == 0.46 && SkeletonRows.share(3) == 0.85)
    }

    @Test("the CLI tiles at 10 CLIs: one per CLI, Not supported for a CLI without Skills, shared readers named")
    func tiles() {
        let world = S.world(.normal, clis: 10)
        let item = world.rows.first { $0.id == "skill::pdf-extract" }!
        let tiles = CLIToggleStates.states(of: item, in: world)
        #expect(tiles.count == 10)
        #expect(tiles.first { $0.cli.id == "aider" }?.presence == .notSupported(noun: "Skills"))
        let codex = tiles.first { $0.cli.id == "codex" }!
        #expect(codex.presence == .on(.neverRan) && codex.sharedWith == ["Cursor CLI", "Amp"])
        #expect(tiles.first { $0.cli.id == "cursor" }?.hold == .via(["Codex"]))
        #expect(tiles.first { $0.cli.id == "kiro" }?.presence == .off)
    }
}

/// The Inbox's presses over the fake core: Remove goes at once with Undo when no file is shared and asks otherwise; Keep
/// moves the selection to the next finding; the head's pick ticks and clears (RD40, RD41, AR4).
@Suite("Inbox actions")
@MainActor
struct InboxActionsTests {
    typealias S = InboxSynthetic

    private func setUp(clis: Int) async -> (FrameFakeCore, FrameModel, InboxPageState, InboxActions, InboxPage) {
        let core = FrameFakeCore()
        let model = FrameModel(core: core, toasts: ToastCenter(announce: false))
        let world = S.world(.normal, clis: clis)
        let page = InboxPage(world: world, figure: world.figure(for: .inbox, loading: [], failed: []), now: S.now)
        let state = InboxPageState()
        let actions = InboxActions(model: model, state: state, page: page, world: world, host: InboxShots.host(.normal))
        return (core, model, state, actions, page)
    }

    private func eventually(_ done: () -> Bool) async -> Bool {
        for _ in 0..<200 where !done() { try? await Task.sleep(for: .milliseconds(5)) }
        return done()
    }

    @Test("Remove N selected at 2 CLIs: one removeMany with the ticked rows' members, ticks cleared after")
    func removeAtOnce() async {
        let (core, _, state, actions, page) = await setUp(clis: 2)
        state.pickSuggested(page.groups[0].suggested)
        let ticked = InboxPage(world: actions.world, figure: .count(page.rows.count, tone: nil), ticked: state.ticked, now: S.now)
        InboxActions(model: actions.model, state: state, page: ticked, world: actions.world, host: actions.host).removeTicked()
        #expect(await eventually { core.count("loadout.removeMany") == 1 })
        #expect(state.confirming == nil)
        #expect(core.sent["loadout.removeMany"]?.contains("claude:hook:h1") == true)
        #expect(await eventually { state.ticked.isEmpty })
    }

    @Test("a shared file asks first; Cancel writes nothing, confirming writes once")
    func removeAsks() async {
        let (core, _, state, actions, page) = await setUp(clis: 10)
        let row = page.row("skill::pdf-extract")!
        actions.perform(row.actions.last!, on: row)
        #expect(state.confirming?.items.first?.losers == ["Claude Code", "Codex", "Cursor CLI", "Amp"])
        actions.cancelConfirmation()
        #expect(state.confirming == nil && core.count("loadout.removeMany") == 0)
        actions.perform(row.actions.last!, on: row)
        actions.confirm()
        #expect(await eventually { core.count("loadout.removeMany") == 1 && state.confirming == nil })
    }

    @Test("Keep stores the finding id and moves the selection to the next finding")
    func keep() async {
        let (core, model, _, actions, page) = await setUp(clis: 2)
        let first = page.rows[0]
        model.router.select(first.id)
        actions.perform(.keep, on: first)
        #expect(await eventually { core.sent["findings.keep"] == first.id && model.router.route.selection == page.rows[1].id })
    }

    @Test("Keep's move to the next finding happens only on Inbox, and only while the kept row is still selected")
    func keepSelectionStaysPut() async {
        let (core, model, _, actions, page) = await setUp(clis: 2)
        let gate = PendingGate()
        core.onCall = { name in if name == "findings.keep" { await gate.wait() } }
        let first = page.rows[0]
        model.router.open(.inbox)
        model.router.select(first.id)
        actions.perform(.keep, on: first)
        // While the write runs the user opens another page.
        model.router.open(.skills)
        model.router.select("skill::chosen")
        await gate.open()
        #expect(await eventually { core.sent["findings.keep"] == first.id && model.writes.pending.isEmpty })
        #expect(model.router.route == FrameRoute(page: .skills, selection: "skill::chosen"), "Keep never selects on another page")
        // On Inbox, a row the user picked meanwhile is not pulled back either.
        let second = page.rows[1]
        model.router.open(.inbox)
        model.router.select(second.id)
        let gate2 = PendingGate()
        core.onCall = { name in if name == "findings.keep" { await gate2.wait() } }
        actions.perform(.keep, on: second)
        model.router.select(page.rows[0].id)
        await gate2.open()
        #expect(await eventually { core.sent["findings.keep"] == second.id && model.writes.pending.isEmpty })
        #expect(model.router.route.selection == page.rows[0].id)
    }

    @Test("the head's pick ticks every suggested row, then clears them")
    func pick() {
        let state = InboxPageState()
        state.pickSuggested(["a", "b"])
        #expect(state.ticked == ["a", "b"])
        state.toggleTick("a")
        state.pickSuggested(["a", "b"])
        #expect(state.ticked == ["a", "b"])
        state.pickSuggested(["a", "b"])
        #expect(state.ticked.isEmpty)
    }

    @Test("Space ticks the selected row when it can be removed, as its checkbox does; other rows ignore it")
    func spaceTicks() async {
        let (_, _, state, actions, _) = await setUp(clis: 2)
        #expect(actions.toggleTick("skill::pdf-extract") && state.ticked == ["skill::pdf-extract"])
        #expect(actions.toggleTick("skill::pdf-extract") && state.ticked.isEmpty)
        #expect(!actions.toggleTick("R::global:allow:Bash") && !actions.toggleTick(nil) && state.ticked.isEmpty)
    }

    @Test("RD46 rule inspector: Capability, Scope and File; the dial writes the rule's own file once while that write runs")
    func ruleDial() async throws {
        let core = RulesFakeCore()
        let model = FrameModel(core: core, toasts: ToastCenter(announce: false))
        let world = S.world(.normal, clis: 2)
        let page = InboxPage(world: world, figure: world.figure(for: .inbox, loading: [], failed: []), now: S.now)
        let actions = InboxActions(model: model, state: InboxPageState(), page: page, world: world, host: InboxShots.host(.normal))
        guard case .rule(let rule, let file) = try #require(page.row("R::global:allow:Bash")).finding.subject else {
            Issue.record("not a rule finding")
            return
        }
        #expect(InboxInspectorFacts.rule(rule, file: file, world: world).map(\.value)
                == ["Run commands", "Global", "~/.claude/settings.json"])
        actions.changeVerdict(rule, in: file, to: .allow)
        #expect(actions.pendingVerdict(rule, in: file) == nil, "the same verdict starts nothing")
        actions.changeVerdict(rule, in: file, to: .deny)
        // The dial's pending step (FE-L2, RB-F3): the verdict it is moving to, from the press until the write is done.
        #expect(actions.pendingVerdict(rule, in: file) == .deny)
        actions.changeVerdict(rule, in: file, to: .ask)
        #expect(actions.pendingVerdict(rule, in: file) == .deny, "a second press while the first runs changes nothing")
        #expect(await eventually { !core.sent("rules.changeVerdict").isEmpty })
        #expect(core.sent("rules.changeVerdict") == ["rules.changeVerdict global  Bash allow deny"],
                "the same verdict writes nothing; a second press while the first runs is dropped")
        #expect(await eventually { actions.pendingVerdict(rule, in: file) == nil })
    }
}

/// The RB-V1 build-review findings on the Inbox: Balance offers no removal, removals and tiles name what the engine needs
/// (links from other rows, shared files), a press acts on the world after a write, a running dialog ignores Esc, and a route
/// changed from outside closes the dialog.
@Suite("Inbox build-review fixes")
@MainActor
struct InboxBuildReviewTests {
    typealias S = InboxSynthetic
    typealias D = FrameTestData

    /// Codex's `bar` is a link to Claude Code's never-ran `foo` (two rows: the link's SKILL.md has no name), the layout of the
    /// engine's `TestRemoveFromSeesALinkInAnotherRow`. `bar` ran, so only `foo` is a finding.
    nonisolated static func linkWorld() -> FrameWorld {
        let foo = D.item("foo", cells: ["claude": D.sessions(0), "codex": .missing], folder: "/h/.claude/skills", realPath: "/h/.claude/skills/foo")
        let bar = D.item("bar", cli: .codex, owner: "link", cells: ["claude": .missing, "codex": D.sessions(5)], folder: "/h/.codex/skills",
                         realPath: "/h/.claude/skills/foo")
        var loadout = D.loadout([foo, bar])
        loadout.folders = [D.folder("/h/.claude/skills", readBy: ["claude"], ownedBy: "claude"),
                           D.folder("/h/.codex/skills", readBy: ["codex"], ownedBy: "codex")]
        return FrameWorld(snapshot: D.snapshot(loadout), now: D.now)
    }

    @MainActor
    final class Models { var all: [FrameModel] = [] }
    private let models = Models()

    private func actions(_ world: FrameWorld, core: FrameFakeCore = FrameFakeCore()) -> (FrameFakeCore, FrameModel, InboxPageState, InboxActions) {
        let model = FrameModel(core: core, toasts: ToastCenter(announce: false))
        models.all.append(model)
        let page = InboxPage(world: world, figure: world.figure(for: .inbox, loading: [], failed: []), now: S.now)
        let state = InboxPageState()
        return (core, model, state, InboxActions(model: model, state: state, page: page, world: world, host: InboxShots.host(.normal)))
    }

    private func eventually(_ done: () -> Bool) async -> Bool {
        for _ in 0..<400 where !done() { try? await Task.sleep(for: .milliseconds(5)) }
        return done()
    }

    @Test("Balance: the inspector offers Add to <CLI> and Keep only, never Remove…; a Clean up row offers Remove…")
    func balanceInspector() throws {
        let item = D.item("deploy", cells: ["claude": D.sessions(9), "codex": .missing])
        var facts = FrameFacts()
        facts.findings.pinned = ["claude", "codex"]
        let world = FrameWorld(snapshot: D.snapshot(D.loadout([item])), facts: facts, now: D.now)
        let page = InboxPage(world: world, figure: world.figure(for: .inbox, loading: [], failed: []), now: D.now)
        let balance = try #require(page.rows.first { $0.finding.job == .balance })
        #expect(InboxInspectorFacts.itemActions(balance) == [.addTo(cli: "codex", title: "Add to Codex"), .keep])
        let normal = InboxPage(world: S.world(.normal, clis: 2), figure: .count(0, tone: nil), now: S.now)
        let never = try #require(normal.row("skill::pdf-extract"))
        #expect(InboxInspectorFacts.itemActions(never) == [.remove(title: "Remove from Claude Code and Codex", asks: false)])
    }

    @Test("Clean up inspector: Remove when it removes at once, Remove… only when it asks first (a file another CLI reads)")
    func inspectorRemoveTitle() throws {
        let alone = try #require(InboxPage(world: S.world(.normal, clis: 2), figure: .count(0, tone: nil), now: S.now).row("skill::pdf-extract"))
        let removeAlone = try #require(InboxInspectorFacts.itemActions(alone).first)
        #expect(removeAlone == .remove(title: "Remove from Claude Code and Codex", asks: false))
        #expect(InboxInspectorFacts.itemActionTitle(removeAlone) == "Remove", "no question follows: no ellipsis")
        let shared = try #require(InboxPage(world: S.world(.normal, clis: 10), figure: .count(0, tone: nil), now: S.now).row("skill::pdf-extract"))
        let removeShared = try #require(InboxInspectorFacts.itemActions(shared).first)
        #expect(removeShared == .remove(title: "Remove…", asks: true))
        #expect(InboxInspectorFacts.itemActionTitle(removeShared) == "Remove…")
        #expect(InboxInspectorFacts.itemActionTitle(.keep) == "Keep")
    }

    @Test("a row another row's link reaches: Remove names the link too, after the confirmation names its readers")
    func removeNamesLinks() async throws {
        let world = Self.linkWorld()
        let foo = try #require(world.rows.first { $0.id == "skill::foo" })
        #expect(RowRemoval.members([foo], in: world) == ["claude:skill:foo", "codex:skill:bar"])
        let (core, _, state, actions) = actions(world)
        actions.remove([foo], control: InboxActions.removeControl(foo.id))
        #expect(state.confirming?.items.first?.losers == ["Claude", "Codex"], "Codex would keep a dangling link")
        actions.confirm()
        #expect(await eventually { core.count("loadout.removeMany") == 1 })
        #expect(core.sent["loadout.removeMany"] == "[\"claude:skill:foo\", \"codex:skill:bar\"]")
    }

    @Test("a tile turned off on a file another CLI reads: the confirmation, then one removeMany of exactly its members, never removeFrom")
    func sharedTile() async throws {
        let world = S.world(.normal, clis: 10)
        let item = try #require(world.rows.first { $0.id == "skill::pdf-extract" })
        let codex = try #require(CLIToggleStates.states(of: item, in: world).first { $0.cli.id == "codex" })
        guard case .confirm(let removal) = RowRemoval.toggle(codex, row: item, in: world) else {
            Issue.record("a shared file asks first")
            return
        }
        let (core, _, state, actions) = actions(world)
        #expect(actions.toggleTile(codex, row: item) == nil && state.confirming != nil && core.calls.isEmpty)
        actions.confirm()
        #expect(await eventually { core.count("loadout.removeMany") == 1 })
        #expect(core.count("loadout.removeFrom") == 0 && core.sent["loadout.removeMany"] == "\(removal.members)")
    }

    @Test("D53: a tile drawn before a write landed is judged on the world after it: the last copy is not removed")
    func staleTile() async throws {
        let world = S.world(.normal, clis: 2)
        let item = try #require(world.rows.first { $0.id == "skill::pdf-extract" })
        let tiles = CLIToggleStates.states(of: item, in: world)
        let claude = try #require(tiles.first { $0.cli.id == "claude" })
        let codex = try #require(tiles.first { $0.cli.id == "codex" })
        #expect(claude.isToggle && codex.isToggle)
        let (core, _, _, made) = actions(world)
        var actions = made
        await actions.toggleTile(claude, row: item)?.value
        #expect(core.count("loadout.removeFrom") == 1)
        // The store's world after Claude Code's copy went: Codex holds the last copy.
        var built = S.snapshot(.normal, clis: 2)
        built.snapshot.loadout?.items.removeAll { $0.key == "skill::pdf-extract" && $0.cli == .claude }
        let after = FrameWorld(snapshot: built.snapshot, facts: built.facts, now: S.now)
        actions.liveWorld = { after }
        #expect(actions.toggleTile(codex, row: item) == nil)
        #expect(core.count("loadout.removeFrom") == 1)
    }

    @Test("D53: two tiles of one item pressed in the same main-actor turn: the item is busy at once, the second starts nothing")
    func twoTilesInOneTurn() async throws {
        let world = S.world(.normal, clis: 2)
        let item = try #require(world.rows.first { $0.id == "skill::code-review" })
        let tiles = CLIToggleStates.states(of: item, in: world)
        let claude = try #require(tiles.first { $0.cli.id == "claude" })
        let codex = try #require(tiles.first { $0.cli.id == "codex" })
        #expect(claude.isToggle && codex.isToggle, "two files: neither tile is the last copy before a write")
        let (core, _, _, actions) = actions(world)
        let first = actions.toggleTile(claude, row: item)
        #expect(actions.isItemBusy(item.id), "pending before the task runs")
        #expect(first != nil && actions.toggleTile(codex, row: item) == nil)
        await first?.value
        #expect(core.count("loadout.removeFrom") == 1 && !actions.isItemBusy(item.id))
    }

    @Test("Esc on a running confirmation does nothing: the dialog stays until the core answered")
    func escWhileRunning() async throws {
        let gate = PendingGate()
        let core = FrameFakeCore()
        core.onCall = { name in if name == "loadout.removeMany" { await gate.wait() } }
        let world = S.world(.normal, clis: 10)
        let (_, model, state, actions) = actions(world, core: core)
        let row = try #require(InboxPage(world: world, figure: .count(0, tone: nil), now: S.now).row("skill::pdf-extract"))
        actions.perform(row.actions.last!, on: row)
        actions.confirm()
        #expect(await eventually { actions.isConfirming })
        let content = FramePageContent.inbox(model: model, fixed: InboxInputs(world: world, figure: .count(0, tone: nil), now: S.now),
                                             host: InboxShots.host(.normal), state: state)
        content.dialog?.cancel()
        #expect(state.confirming != nil, "Esc reaches the dialog's cancel through the frame; it must wait for the write")
        await gate.open()
        #expect(await eventually { state.confirming == nil })
    }

    @Test("a route changed from outside (the glance widget) closes the dialog; it never comes back stale")
    func routeClosesDialog() throws {
        let world = S.world(.normal, clis: 10)
        let (_, model, state, actions) = actions(world)
        let row = try #require(InboxPage(world: world, figure: .count(0, tone: nil), now: S.now).row("skill::pdf-extract"))
        actions.perform(row.actions.last!, on: row)
        let fixed = InboxInputs(world: world, figure: .count(0, tone: nil), now: S.now)
        #expect(FramePageContent.inbox(model: model, fixed: fixed, host: InboxShots.host(.normal), state: state).dialog != nil)
        model.router.go(to: .window("codex:primary"))
        model.router.go(to: FrameRoute(page: .inbox))
        #expect(FramePageContent.inbox(model: model, fixed: fixed, host: InboxShots.host(.normal), state: state).dialog == nil)
    }

    @Test("RD-R16: Remove, Add to and Change to Ask each have a menu shortcut, not a plain letter")
    func rowShortcuts() {
        #expect(InboxAction.remove(title: "Remove…", asks: true).shortcut == .remove)
        #expect(InboxAction.addTo(cli: "codex", title: "Add to Codex").shortcut == .addTo)
        #expect(InboxAction.changeToAsk.shortcut == .changeToAsk)
    }

    @Test("RD-R16: Copy Command and Show Terminal rows have menu shortcuts; no row's actions clash with each other or the frame")
    func copyAndTerminalShortcuts() {
        #expect(InboxAction.copyCommand("x").shortcut == .copyCommand)
        #expect(InboxAction.showTerminal(pid: 4).shortcut == .showTerminal && InboxAction.terminalNotFound.shortcut == .showTerminal)
        let page = InboxPage(world: S.world(.normal, clis: 10), figure: .count(0, tone: nil), now: S.now)
        let ids = Set(page.rows.flatMap { $0.actions.map(\.id) })
        #expect(ids.isSuperset(of: ["copyCommand", "showTerminal"]), "the world has a failing Hook and a waiting session")
        for row in page.rows {
            let actions = row.actions.map { FrameRowAction(id: $0.id, title: $0.title, shortcut: $0.shortcut) {} }
            #expect(FrameRowAction.conflicts(in: actions).isEmpty, "\(row.title)")
            #expect(actions.allSatisfy { $0.shortcut == nil || $0.menuShortcut != nil }, "menu keys, never a plain letter")
        }
    }

    // MARK: RB-F3 (round 2)

    @Test("the confirmation's Remove is pending before it returns: Return twice writes once")
    func confirmClaimsAtOnce() async throws {
        let gate = PendingGate()
        let core = FrameFakeCore()
        core.onCall = { name in if name == "loadout.removeMany" { await gate.wait() } }
        let world = S.world(.normal, clis: 10)
        let (_, model, state, actions) = actions(world, core: core)
        let row = try #require(InboxPage(world: world, figure: .count(0, tone: nil), now: S.now).row("skill::pdf-extract"))
        actions.perform(row.actions.last!, on: row)
        let first = actions.confirm()
        #expect(first != nil && actions.isConfirming && model.writes.isRowBusy("skill::pdf-extract"), "pending before the press returns")
        #expect(actions.confirm() == nil, "the second press in the same turn starts nothing")
        await gate.open()
        await first?.value
        #expect(core.count("loadout.removeMany") == 1 && state.confirming == nil)
    }

    @Test("one busy key per row across pages: a Skills write of the item holds the Inbox tiles of it")
    func rowBusyAcrossPages() async throws {
        let world = S.world(.normal, clis: 2)
        let item = try #require(world.rows.first { $0.id == "skill::code-review" })
        let claude = try #require(CLIToggleStates.states(of: item, in: world).first { $0.cli.id == "claude" })
        let gate = PendingGate()
        let core = FrameFakeCore()
        core.onCall = { name in if name == "loadout.removeFrom" { await gate.wait() } }
        let (_, model, _, actions) = actions(world, core: core)
        let skills = model.writes.start(.removeFrom(item, clis: ["codex"], registry: world.snapshot.registry,
                                                    control: EquipControl.toggle(item.id, "codex")))
        #expect(skills != nil && actions.isItemBusy(item.id))
        #expect(actions.toggleTile(claude, row: item) == nil)
        await gate.open()
        _ = await skills?.value
        #expect(core.count("loadout.removeFrom") == 1 && !actions.isItemBusy(item.id))
    }

    @Test("a Window finding's times are the Limits page's (LimitsClockWording), not v5's")
    func windowTimes() throws {
        let page = InboxPage(world: S.world(.normal, clis: 2), figure: .count(0, tone: nil), now: S.now)
        let row = try #require(page.rows.first { $0.id.hasPrefix("W:codex:") })
        guard case .window(let pace) = row.finding.subject else {
            Issue.record("not a Window finding")
            return
        }
        #expect(row.evidence.hasSuffix("resets \(LimitsClockWording.resetsAt(pace.window, now: S.now))"))
        let resets = try #require(InboxInspectorFacts.window(pace, entry: nil, now: S.now).first { $0.key == "Resets" })
        let span = LimitsClockWording.resetsIn(pace.window, now: S.now).map { ", in \($0)" } ?? ""
        #expect(resets.value == LimitsClockWording.resetsAt(pace.window, now: S.now) + span)
    }

    @Test("the dialog-10 shot draws its dialog, after the first-row rule the page runs on opening")
    func dialogShotDraws() throws {
        let shot = try #require(InboxShots.shots.first { $0.name == "dialog-10" })
        let world = S.world(shot.state, clis: shot.clis)
        let model = FrameModel(core: FrameFakeCore(), toasts: ToastCenter(announce: false), route: FrameRoute(page: .inbox))
        models.all.append(model)
        let state = InboxPageState()
        shot.prepare(state, world, ToastCenter(announce: false), model.router)
        let page = InboxPage(world: world, figure: world.figure(for: .inbox, loading: [], failed: []), now: S.now)
        model.router.keepSelection(onPage: .inbox, among: page.order)
        let fixed = InboxInputs(world: world, figure: world.figure(for: .inbox, loading: [], failed: []), now: S.now)
        #expect(FramePageContent.inbox(model: model, fixed: fixed, host: InboxShots.host(shot.state), state: state).dialog != nil)
    }

    @Test("a removal hands the selection to the next row that stays, never back to the first row")
    func selectionAfterRemoval() {
        let order = ["a", "b", "b:fail", "c", "bal:b", "d"]
        // The selected row is removed: the next row that stays, past the removed item's own other findings.
        #expect(InboxActions.selectionAfterRemoval(of: ["b"], selection: "b", order: order) == "c")
        // Several removed at once (Remove N): past all of them.
        #expect(InboxActions.selectionAfterRemoval(of: ["b", "c"], selection: "b", order: order) == "d")
        // The last row removed: the one before it.
        #expect(InboxActions.selectionAfterRemoval(of: ["d"], selection: "d", order: order) == "bal:b")
        // The only row: nothing is selected.
        #expect(InboxActions.selectionAfterRemoval(of: ["a"], selection: "a", order: ["a"]) == nil)
        // Another row is selected, or none: the selection stays as it is.
        #expect(InboxActions.selectionAfterRemoval(of: ["b"], selection: "a", order: order) == "a")
        #expect(InboxActions.selectionAfterRemoval(of: ["b"], selection: nil, order: order) == nil)
    }
}
