import Foundation
import Testing
@testable import SpaceVibe

/// The Hooks page of the dark mock (PT-R4, `src/pages/hooks.mjs`): what each state shows, that the hero equals the sidebar,
/// the tiles and pills count the rows, how rows group by event at 2 and 10 CLIs, the panel's words and actions, which rows may
/// be written, and the removal writes.
@Suite("Hooks page model")
@MainActor
struct HooksListModelTests {
    static let claudeEvents = ["SessionStart", "UserPromptSubmit", "PreToolUse", "PermissionRequest", "PostToolUse", "PostToolUseFailure",
                               "Notification", "SubagentStart", "SubagentStop", "Elicitation", "ElicitationResult", "TeammateIdle",
                               "PreCompact", "PostCompact", "Stop", "StopFailure", "SessionEnd"]
    static let codexEvents = ["SessionStart", "UserPromptSubmit", "PreToolUse", "PermissionRequest", "PostToolUse", "SubagentStart",
                              "SubagentStop", "Interrupt", "Stop", "SessionEnd"]

    static func hook(
        _ hash: String, cli: CoreCLI = .claude, event: String = "PreToolUse", command: String? = nil, dead: Bool = false,
        owner: String = "user", project: String? = nil, avg: Int? = nil, cells: CoreCLICells
    ) -> CoreInventoryHook {
        let file = project.map { "\($0)/.claude/settings.json" } ?? (cli == .claude ? "/h/.claude/settings.json" : "/h/.codex/hooks.json")
        return CoreInventoryHook(
            id: "\(cli.rawValue):hook:\(hash)\(project ?? "")", cli: cli, kind: .hook, event: event, matcher: nil,
            command: command ?? "~/.\(cli.rawValue)/hooks/\(hash).sh", timeout: nil, async: false, owner: owner,
            removable: owner == "user" && project == nil, dead: dead, paths: [], hash: hash, file: file,
            scope: project == nil ? .global : .project, project: project, key: "hook:\(project ?? ""):\(hash)", cells: nil, cliCells: cells,
            usage: avg.map { CoreHookUsage(runs: 1, avgMs: $0, totalMs: 0, errors: 0, last: nil) }
        )
    }

    static func runs(_ n: Int, errors: Int = 0, week: [Int]? = nil, note: String? = nil) -> CoreCLICell {
        .runs(count: n, errors: errors, last: n > 0 ? "2026-01-14" : nil, note: note,
              week: week.map { $0.enumerated().map { CoreHookDay(day: "2026-01-0\($0.offset + 1)", runs: 1, errors: $0.element) } } ?? [])
    }

    static let codexUM = CoreCLICell.unmeasurable(reason: "Codex logs no hook runs")

    /// The mock's set, trimmed: two dead, one never ran, one failing, healthy ones, a project's, two Codex.
    static var sample: [CoreInventoryHook] {
        [
            hook("lint", event: "PreToolUse", dead: true, cells: ["claude": runs(0), "codex": .missing]),
            hook("notify", event: "Stop", dead: true, cells: ["claude": runs(0), "codex": .missing]),
            hook("guard", event: "PreToolUse", command: "python3 ~/.claude/hooks/guard.py", cells: ["claude": runs(1204, errors: 6, week: [0, 0, 0, 0, 0, 0, 0]), "codex": .missing]),
            hook("format", event: "PostToolUse", avg: 214, cells: ["claude": runs(812, errors: 14, week: [2, 2, 2, 2, 2, 2, 2]), "codex": .missing]),
            hook("load", event: "SessionStart", avg: 120, cells: ["claude": runs(96), "codex": .missing]),
            hook("prompt", event: "UserPromptSubmit", cells: ["claude": runs(0), "codex": .missing]),
            hook("lint-p", event: "PostToolUse", project: "/w/payments-web", cells: ["claude": runs(0), "codex": .missing]),
            hook("cx-guard", cli: .codex, event: "PreToolUse", cells: ["claude": .missing, "codex": codexUM]),
            hook("cx-int", cli: .codex, event: "Interrupt", cells: ["claude": .missing, "codex": codexUM]),
        ]
    }

    /// As the core sends them: one cell per registry CLI, Missing or Not supported where the test gave none.
    static func loadout(_ hooks: [CoreInventoryHook], usage: CoreLoadoutRows.UsageState = .ready,
                        registry: [CoreRegistryCLI] = FrameTestData.registry) -> CoreLoadoutRows {
        let filled = hooks.map { hook -> CoreInventoryHook in
            var copy = hook
            for cli in registry where copy.cliCells?[cli.id] == nil { copy.cliCells?[cli.id] = cli.supports.hook ? .missing : .notSupported }
            return copy
        }
        var rows = FrameTestData.loadout(hooks: filled, usage: usage)
        rows.events = ["claude": claudeEvents, "codex": codexEvents]
        rows.roots = ["claude": "/h/.claude", "codex": NSHomeDirectory() + "/.codex"]
        return rows
    }

    static func model(_ given: [CoreInventoryHook]? = nil, registry: [CoreRegistryCLI] = FrameTestData.registry,
                      view: HooksViewState = HooksViewState(), usage: CoreLoadoutRows.UsageState = .ready,
                      loading: Set<FrameSource> = [], failed: Set<FrameSource> = []) -> HooksListModel {
        let hooks = given ?? sample
        let world = FrameWorld(snapshot: FrameTestData.snapshot(loadout(hooks, usage: usage, registry: registry), registry: registry), now: FrameTestData.now)
        return HooksListModel(world: world, loading: loading, failed: failed, failure: failed.isEmpty ? nil : "No hook file could be read.",
                              view: view)
    }

    // MARK: Lifecycle

    @Test("the firing order merges both CLIs' lists: Codex's Interrupt lands before Stop")
    func firingOrder() {
        let order = HooksLifecycle.firingOrder(["claude": Self.claudeEvents, "codex": Self.codexEvents], registry: ["claude", "codex"])
        #expect(order == ["SessionStart", "UserPromptSubmit", "PreToolUse", "PermissionRequest", "PostToolUse", "PostToolUseFailure",
                          "Notification", "SubagentStart", "SubagentStop", "Elicitation", "ElicitationResult", "TeammateIdle",
                          "PreCompact", "PostCompact", "Interrupt", "Stop", "StopFailure", "SessionEnd"])
        #expect(HooksLifecycle.firingOrder([:], registry: ["claude"]) == HooksLifecycle.commonEvents)
    }

    @Test("rows group by event in firing order at 2 and at 10 CLIs, the core's order inside an event: one shape")
    func groupsByEvent() {
        for registry in [FrameTestData.registry, FrameTestData.registry(count: 10)] {
            let list = Self.model(registry: registry)
            #expect(list.groups.map(\.event) == ["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "Interrupt", "Stop"])
            #expect(list.groups.first { $0.event == "PreToolUse" }?.rows.map(\.id) == ["hook::lint@claude", "hook::guard@claude", "hook::cx-guard@codex"])
            #expect(list.visible.count == 9)
        }
    }

    // MARK: Hero, tiles and pills

    @Test("the hero is the dead Hooks, the sidebar's figure; the tiles count failing in 7 days, never ran and every Hook per agent")
    func heroAndTiles() {
        let list = Self.model()
        let world = FrameWorld(snapshot: FrameTestData.snapshot(Self.loadout(Self.sample)), now: FrameTestData.now)
        // lint and notify are dead; prompt and the project's lint-p never ran (D17: a dead one is not counted again).
        #expect(list.figures.dead == 2)
        #expect(FrameSidebarValue(figure: world.figure(for: .hooks, loading: [], failed: []), page: .hooks).text == "2")
        #expect(list.figures.failing == 1 && !list.figures.failingUnknown, "format has errors in 7 days; guard's 6 are older")
        #expect(list.figures.neverRan == 2 && !list.figures.neverRanAllProject)
        #expect(list.figures.total == 9)
        #expect(list.figures.perAgent == [HooksFigures.AgentCount(name: "Claude", count: 7), HooksFigures.AgentCount(name: "Codex", count: 2)])
        #expect(HooksFilter.allCases.map { list.count($0) } == [9, 2, 1, 2])
    }

    @Test("no 7-day count from the core: With errors is unknown, never 0; a project-only Never ran says so")
    func unknownWeek() {
        let hooks = [Self.hook("old", cells: ["claude": Self.runs(40, errors: 9), "codex": .missing]),
                     Self.hook("p", project: "/w/bench", cells: ["claude": Self.runs(0), "codex": .missing])]
        let list = Self.model(hooks)
        #expect(list.figures.failingUnknown && list.figures.failing == 0)
        #expect(list.row("hook::old@claude")?.errorsLastWeek == nil && list.row("hook::old@claude")?.isFailing == false)
        #expect(list.figures.neverRanAllProject)
        #expect(HooksPanelFacts.stats(list.row("hook::old@claude")!)[1]
                == PanelStat(label: "Errors · last 7 days", figure: "unknown", unit: "", tone: .unmeasured))
    }

    @Test("the pills filter the rows and clear the ticks; a tick the pill hides never reaches a removal; an empty pick says so")
    func pills() {
        #expect(Self.model(view: HooksViewState(filter: .dead)).visible.map(\.id) == ["hook::lint@claude", "hook::notify@claude"])
        #expect(Self.model(view: HooksViewState(filter: .errors)).visible.map(\.id) == ["hook::format@claude"])
        #expect(Set(Self.model(view: HooksViewState(filter: .neverRan)).visible.map(\.id))
                == ["hook::prompt@claude", "hook:/w/payments-web:lint-p@claude"])
        let view = HooksViewState(isSelecting: true).toggling("hook::lint@claude").toggling("hook::guard@claude")
        #expect(Self.model(view: HooksViewState(filter: .dead, isSelecting: true, ticked: view.ticked)).removal.map(\.id) == ["hook::lint@claude"])
        #expect(view.filtering(.dead).ticked.isEmpty && view.filtering(cli: "codex").ticked.isEmpty && view.selecting(false).ticked.isEmpty)
        let codex = Self.model(view: HooksViewState(cli: "codex"))
        #expect(codex.visible.map(\.id) == ["hook::cx-guard@codex", "hook::cx-int@codex"])
        #expect(codex.figures.dead == 2, "the hero is the sidebar's figure, every agent")
        #expect(Self.model(view: HooksViewState(filter: .dead, cli: "codex")).noMatch == "No Codex hook is dead.")
        #expect(Self.model().noMatch == nil)
        #expect(Self.model(Self.sample.filter { $0.cli == .claude }, view: HooksViewState(cli: "codex")).noMatch == "Codex has no hooks.")
    }

    @Test("the page opens on the first dead Hook shown (mock S70), else the first row")
    func openingOrder() {
        #expect(Self.model().openingOrder.first == "hook::lint@claude")
        let alive = Self.sample.filter { !$0.dead }
        #expect(Self.model(alive).openingOrder.first == "hook::load@claude")
    }

    @Test("RD46: a Hook both CLIs hold is a row per CLI, each with its own tile and runs")
    func oneCLIPerRow() throws {
        let shared = [Self.hook("both", event: "Stop", cells: ["claude": Self.runs(0), "codex": Self.codexUM]),
                      Self.hook("both", cli: .codex, event: "Stop", cells: ["claude": Self.runs(0), "codex": Self.codexUM])]
        let list = Self.model(Self.sample + shared)
        let stop = try #require(list.groups.first { $0.event == "Stop" })
        #expect(stop.rows.map(\.id) == ["hook::notify@claude", "hook::both@claude", "hook::both@codex"])
        #expect(list.holder(of: stop.rows[2])?.name == "Codex")
        #expect(list.row("hook::both@claude")?.runs == .count(0) && list.row("hook::both@codex")?.runs == .unmeasurable)
        #expect(HooksRowWording.spoken(stop.rows[2], cli: "Codex") == "both.sh, Stop, Codex, runs unmeasurable")
        #expect(HooksRowWording.spoken(stop.rows[0], cli: "Claude Code") == "notify.sh, Stop, Claude Code, 0 runs, dead, script missing")
    }

    @Test("a dead Hook with runs in the logs shows them (inventory.md: counted like any other)")
    func deadWithRuns() {
        let list = Self.model([Self.hook("gone", dead: true, cells: ["claude": Self.runs(3), "codex": .missing])])
        #expect(list.row("hook::gone@claude")?.runs == .count(3))
        #expect(list.row("hook::gone@claude")?.isDead == true && list.row("hook::gone@claude")?.isIdle == false)
    }

    @Test("the list's markers and figures: a dead Hook's missing script, a project's lock, a Codex Hook's runs as a word")
    func markers() {
        let list = Self.model()
        #expect(HooksListCard.marker(list.row("hook::lint@claude")!) == .dead)
        #expect(HooksListCard.marker(list.row("hook:/w/payments-web:lint-p@claude")!) == .readOnly)
        #expect(HooksListCard.marker(list.row("hook::cx-guard@codex")!) == nil)
        #expect(HooksListCard.runs(list.row("hook::guard@claude")!, cli: "Claude") == .runs("1,204", isIdle: false))
        #expect(HooksListCard.runs(list.row("hook::lint@claude")!, cli: "Claude") == .runs("0", isIdle: true))
        guard case .word(let word, _) = HooksListCard.runs(list.row("hook::cx-guard@codex")!, cli: "Codex") else {
            Issue.record("a Codex Hook's runs are a word, never 0")
            return
        }
        #expect(word == "unmeasurable")
    }

    // MARK: Panel

    @Test("the panel's sub-line, stats and note for a dead, a failing, a Codex and a project Hook")
    func panelFacts() {
        let list = Self.model()
        let lint = list.row("hook::lint@claude")!
        #expect(HooksPanelFacts.subLine(lint) == "Hook · no matcher · global hook")
        #expect(HooksPanelFacts.stats(lint) == [PanelStat(label: "Runs", figure: "0", unit: "runs"),
                                                PanelStat(label: "Errors · last 7 days", figure: "unknown", unit: "", tone: .unmeasured)])
        guard case .dead = HooksPanelFacts.note(lint, cli: "Claude") else {
            Issue.record("a dead Hook gets the amber note")
            return
        }
        let format = list.row("hook::format@claude")!
        #expect(HooksPanelFacts.stats(format)[1] == PanelStat(label: "Errors · last 7 days", figure: "14", unit: "errors", tone: .critical))
        guard case .failing = HooksPanelFacts.note(format, cli: "Claude") else {
            Issue.record("a failing Hook gets its note")
            return
        }
        let codex = list.row("hook::cx-guard@codex")!
        #expect(HooksPanelFacts.stats(codex).allSatisfy { $0.figure == "unmeasurable" && $0.tone == .unmeasured })
        #expect(HooksPanelFacts.note(codex, cli: "Codex") == .prose("Codex does not log hook runs, so its runs and errors cannot be measured."))
        let project = list.row("hook:/w/payments-web:lint-p@claude")!
        #expect(HooksPanelFacts.subLine(project) == "Hook · no matcher · project hook payments-web · read-only")
        #expect(project.files == ["/w/payments-web/.claude/settings.json"])
    }

    @Test("the panel's actions: Remove Hook filled and Keep on a dead or never ran Hook, the trash icon on one that runs, none on a project's")
    func panelActions() {
        let list = Self.model()
        let dead = HooksPanelFacts.actions(list.row("hook::lint@claude")!, kept: [])
        #expect(dead.removeIsPrimary && dead.keep == .keep && dead.reveal && dead.copy && !dead.removeIcon)
        #expect(HooksPanelFacts.actions(list.row("hook::lint@claude")!, kept: ["hook::lint@claude"]).keep == .stopKeeping)
        let running = HooksPanelFacts.actions(list.row("hook::guard@claude")!, kept: [])
        #expect(running.removeIcon && !running.removeIsPrimary && running.keep == nil)
        let codex = HooksPanelFacts.actions(list.row("hook::cx-guard@codex")!, kept: [])
        #expect(!codex.removeIcon && !codex.removeIsPrimary && codex.keep == nil && codex.reveal && codex.copy)
        #expect(HooksPanelFacts.actions(list.row("hook:/w/payments-web:lint-p@claude")!, kept: []).isEmpty, "S42: a project Hook has no action group")
    }

    @Test("the idle panel lists dead, errored in 7 days and never ran; Remove All Dead takes only writable dead Hooks")
    func idleLists() {
        let list = Self.model()
        #expect(list.deadRows.map(\.id) == ["hook::lint@claude", "hook::notify@claude"])
        #expect(list.failingRows.map(\.id) == ["hook::format@claude"])
        #expect(Set(list.neverRanRows.map(\.id)) == ["hook::prompt@claude", "hook:/w/payments-web:lint-p@claude"])
        #expect(list.removableDead.count == 2)
        #expect(HooksPanelFacts.taskSubLine(list.row("hook::lint@claude")!, tail: "script missing") == "PreToolUse · script missing")
        #expect(HooksPanelFacts.removeTickedTitle(3) == "Remove 3 Hooks" && HooksPanelFacts.removeTickedTitle(1) == "Remove Hook")
    }

    // MARK: Writes offered

    @Test("only Claude Code Hooks outside projects and plugins are writable; Codex, project and plugin rows offer only Copy Command")
    func writable() {
        let hooks = Self.sample + [Self.hook("plug", owner: "acme", cells: ["claude": Self.runs(0), "codex": .missing])]
        let list = Self.model(hooks)
        let state = HooksPageState()
        let toasts = ToastCenter(announce: false)
        #expect(list.row("hook::lint@claude")?.isWritable == true)
        #expect(list.row("hook::lint@claude")?.removalIDs == ["claude:hook:lint"])
        #expect(list.row("hook::cx-guard@codex")?.readOnly == .notClaudeCode)
        #expect(list.row("hook:/w/payments-web:lint-p@claude")?.readOnly == .project("payments-web"))
        #expect(list.row("hook::plug@claude")?.readOnly == .plugin)
        for id in ["hook::cx-guard@codex", "hook:/w/payments-web:lint-p@claude", "hook::plug@claude"] {
            let row = list.row(id)!
            #expect(!row.isWritable && HooksFrame.actions(for: row, state: state, toasts: toasts).map(\.id) == [HooksFrame.copyID])
            #expect(HooksRemoval.write([row], registry: FrameTestData.registry) == nil)
        }
        let actions = HooksFrame.actions(for: list.row("hook::lint@claude")!, state: state, toasts: toasts)
        #expect(actions.map(\.title) == ["Remove Hook", "Copy Command"] && actions[0].isDestructive)
        #expect(actions[1].shortcut == .copyCommand)
        #expect(FrameRowAction.conflicts(in: actions).isEmpty)
    }

    @Test("select mode: only writable rows shown can be ticked; Space ticks the selected one; Select waits for the scan")
    func selectMode() {
        let selecting = Self.model(view: HooksViewState(isSelecting: true))
        #expect(selecting.tickable == ["hook::lint@claude", "hook::notify@claude", "hook::guard@claude", "hook::format@claude",
                                       "hook::load@claude", "hook::prompt@claude"])
        #expect(selecting.spaceTicks("hook::lint@claude") == "hook::lint@claude")
        #expect(selecting.spaceTicks("hook::cx-guard@codex") == nil, "SpaceVibe writes Hooks only into Claude Code")
        #expect(Self.model().spaceTicks("hook::lint@claude") == nil, "Space ticks only in select mode")
        #expect(Self.model().canSelect && !Self.model(usage: .scanning).canSelect && !Self.model([]).canSelect)
    }

    @Test("Copy Command copies the command whole and says so when the core masked a credential in it (S-R3)")
    func copyCommand() throws {
        let masked = "curl -H 'Authorization: Bearer •••' https://hooks.example.com/notify"
        let hooks = Self.sample + [Self.hook("curl", event: "Stop", command: masked, cells: ["claude": Self.runs(3), "codex": .missing])]
        let list = Self.model(hooks, view: HooksViewState())
        let state = HooksPageState()
        var copied: [String] = []
        state.copyToPasteboard = { copied.append($0) }
        let toasts = ToastCenter(announce: false)
        state.copyCommand(try #require(list.row("hook::curl@claude")), toasts: toasts)
        #expect(copied == [masked] && toasts.current?.message == ToastText.copiedMasked)
        state.copyCommand(try #require(list.row("hook::lint@claude")), toasts: toasts)
        #expect(copied.last == "~/.claude/hooks/lint.sh" && toasts.current?.message == HooksPageState.copiedToast)
    }

    @Test("the list foot names the agents without Hooks; the menu lists them disabled")
    func notSupported() {
        #expect(Self.model().notSupportedLine == nil)
        let ten = Self.model(registry: FrameTestData.registry(count: 10))
        #expect(ten.notSupportedLine?.hasSuffix(": hooks not supported yet") == true)
        #expect(ten.cliOptions.filter { !$0.isSupported }.map(\.cli.id) == ["cli3", "cli5", "cli7", "cli9"])
    }

    // MARK: States

    @Test("each state: the first read is loading, the scan judges nothing yet, a failed first read is failed, no Hook is empty")
    func phases() {
        let world = FrameWorld(snapshot: FrameSnapshot(), now: FrameTestData.now)
        #expect(HooksListModel(world: world, loading: [.loadout], failed: [], failure: nil, view: HooksViewState()).phase == .loading)
        #expect(HooksListModel(world: world, loading: [], failed: [.loadout], failure: "No hook file could be read.", view: HooksViewState()).phase
                == .failed("No hook file could be read."))
        #expect(Self.model(loading: [.loadout]).figures.dead == nil)
        let scanning = Self.model(usage: .scanning)
        #expect(scanning.phase == .normal && scanning.isScanning && scanning.figures.dead == nil && scanning.figures.total == 9)
        #expect(scanning.count(.dead) == nil && scanning.visible.count == 9, "while the scan runs every row shows, unjudged")
        let empty = Self.model([])
        #expect(empty.phase == .empty && empty.figures.total == 0)
        #expect(Self.model().phase == .normal)
    }

    @Test("an unreadable Codex hook file names Codex in the banner")
    func unreadable() {
        let hooks = Self.sample.filter { $0.cli == .claude }.map { hook -> CoreInventoryHook in
            var copy = hook
            copy.cliCells?["codex"] = .unknown
            return copy
        }
        let list = Self.model(hooks)
        #expect(list.unreadable.map(\.id) == ["codex"])
        #expect(list.row("hook::prompt@claude")?.isNeverRan == true, "RD-R10: a Claude Code-only Never ran Hook still counts")
    }

    @Test("the worst case: a 4.8M-run Hook, a long command and 60 rows keep one shape")
    func worstCase() {
        let long = "python3 ~/.claude/hooks/guard.py --deny 'rm -rf' --log ~/Library/Logs/claude-guard/guard.jsonl"
        var hooks = [Self.hook("big", command: long, cells: ["claude": Self.runs(4_830_112, week: [0, 0, 0, 0, 0, 0, 1]), "codex": .missing])]
        hooks += (0..<60).map { Self.hook("h\($0)", event: Self.claudeEvents[$0 % 17], cells: ["claude": Self.runs($0), "codex": .missing]) }
        let list = Self.model(hooks)
        #expect(list.row("hook::big@claude")?.label == "guard.py")
        #expect(list.row("hook::big@claude")?.runs == .count(4_830_112))
        #expect(list.visible.count == 61 && list.groups.count == 17)
    }

    // MARK: Writes

    @Test("removals are one loadout.removeMany write naming only Claude Code members; the control shows pending at its button")
    func writes() throws {
        let shared = [Self.hook("both", cells: ["claude": Self.runs(0), "codex": Self.codexUM]),
                      Self.hook("both", cli: .codex, cells: ["claude": Self.runs(0), "codex": Self.codexUM])]
        let list = Self.model(Self.sample + shared)
        let registry = FrameTestData.registry
        let lint = list.row("hook::lint@claude")!, notify = list.row("hook::notify@claude")!
        #expect(HooksRemoval.write([lint], registry: registry)?.control == "hooks:remove:hook::lint@claude")
        #expect(HooksRemoval.write([lint, notify], registry: registry)?.control == HooksRemoval.selectedControl)
        #expect(HooksRemoval.write(list.removableDead, registry: registry, control: HooksRemoval.deadControl)?.control == HooksRemoval.deadControl)
        let both = try #require(list.row("hook::both@claude"))
        #expect(both.cli == "claude" && both.removalIDs == ["claude:hook:both"])
        let codex = try #require(list.row("hook::both@codex"))
        #expect(codex.readOnly == .notClaudeCode && codex.removalIDs.isEmpty && codex.runs == .unmeasurable)
    }

    @Test("one Hook removes at once with Undo (Hooks never ask); a refusal is the core's sentence")
    func removeOne() async throws {
        let core = FrameFakeCore()
        core.loadout = Self.loadout(Self.sample)
        let toasts = ToastCenter(announce: false)
        let model = FrameModel(core: core, toasts: toasts, route: FrameRoute(page: .hooks))
        await model.store.start()
        let list = HooksListModel.from(model.store, view: HooksViewState())
        let write = try #require(HooksRemoval.write([list.row("hook::lint@claude")!], registry: model.store.snapshot.registry))
        #expect(await model.writes.perform(write))
        #expect(core.count("loadout.removeMany") == 1)
        #expect(core.sent["loadout.removeMany"] == "[\"claude:hook:lint\"]")
        #expect(toasts.current?.message == "Removed Hook lint.sh from Claude. settings.json was edited")
        #expect(toasts.canUndoByKey)

        core.writeResult = .failure(CoreError("Couldn’t remove lint.sh: ~/.claude/settings.json changed since SpaceVibe read it. Nothing changed.", status: 409))
        #expect(await model.writes.perform(write) == false)
        #expect(toasts.current?.tone == .danger)
        #expect(toasts.current?.message.hasPrefix("Couldn’t remove lint.sh") == true)
    }

    @Test("Remove N Hooks is one write and one Undo for every ticked row shown, and select mode ends")
    func removeTicked() async throws {
        let core = FrameFakeCore()
        core.loadout = Self.loadout(Self.sample)
        let toasts = ToastCenter(announce: false)
        let model = FrameModel(core: core, toasts: toasts, route: FrameRoute(page: .hooks))
        await model.store.start()
        let state = HooksPageState.of(model)
        state.setSelecting(true)
        for id in ["hook::lint@claude", "hook::notify@claude", "hook::cx-guard@codex"] { state.toggle(id) }
        let list = state.list()
        #expect(list.removal.map(\.id) == ["hook::lint@claude", "hook::notify@claude"])
        state.removeTicked(list.removal)
        for _ in 0..<200 where state.view.isSelecting { try await Task.sleep(for: .milliseconds(10)) }
        #expect(core.count("loadout.removeMany") == 1)
        #expect(core.sent["loadout.removeMany"].map { $0.contains("claude:hook:lint") && $0.contains("claude:hook:notify") } == true)
        #expect(toasts.current?.message == "Removed 2 Hooks from Claude. settings.json was edited")
        #expect(!state.view.isSelecting && state.view.ticked.isEmpty)
    }

    @Test("the page state is one per frame model and drops a removed row's tick and selection; the × closes the panel")
    func pageState() async throws {
        let core = FrameFakeCore()
        core.loadout = Self.loadout(Self.sample)
        let model = FrameModel(core: core, toasts: ToastCenter(announce: false), route: FrameRoute(page: .hooks))
        await model.store.start()
        let state = HooksPageState.of(model)
        #expect(HooksPageState.of(model) === state)
        state.filter(.dead)
        #expect(state.list().visible.count == 2)
        state.select("hook::lint@claude")
        state.closePanel()
        #expect(state.isPanelClosed && model.router.route.selection == nil)
        state.select("hook::lint@claude")
        #expect(!state.isPanelClosed)
        state.setSelecting(true)
        state.toggle("hook::lint@claude")
        state.remove(state.list().row("hook::lint@claude")!)
        for _ in 0..<200 where !state.view.ticked.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
        #expect(state.view.ticked.isEmpty)
        #expect(model.router.route.selection == nil)
    }

    @Test("Keep writes findings.keep for the row, journaled")
    func keep() async throws {
        let core = FrameFakeCore()
        core.loadout = Self.loadout(Self.sample)
        let model = FrameModel(core: core, toasts: ToastCenter(announce: false), route: FrameRoute(page: .hooks))
        await model.store.start()
        let state = HooksPageState.of(model)
        state.keep(state.list().row("hook::lint@claude")!)
        for _ in 0..<200 where core.count("findings.keep") == 0 { try await Task.sleep(for: .milliseconds(10)) }
        #expect(core.count("findings.keep") == 1 && core.sent["findings.keep"] == "hook::lint@claude")
    }
}
