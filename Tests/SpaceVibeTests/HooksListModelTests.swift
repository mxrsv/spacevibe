import Foundation
import Testing
@testable import SpaceVibe

/// The redesign's Hooks page (RB-R3): what each state shows, that the hero equals the rows, how rows group by lifecycle
/// stage at 2 and 10 CLIs, which rows may be written and which actions they offer, and the removal writes.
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

    /// The mock's set (`src/a-core.js` HOOKS), trimmed: two dead, one never ran, one failing, healthy ones, a project's, two Codex.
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
                              view: view, now: FrameTestData.now)
    }

    // MARK: Lifecycle

    @Test("the firing order merges both CLIs' lists: Codex's Interrupt lands before Stop, as the mock's HEV_ALL")
    func firingOrder() {
        let order = HooksLifecycle.firingOrder(["claude": Self.claudeEvents, "codex": Self.codexEvents], registry: ["claude", "codex"])
        #expect(order == ["SessionStart", "UserPromptSubmit", "PreToolUse", "PermissionRequest", "PostToolUse", "PostToolUseFailure",
                          "Notification", "SubagentStart", "SubagentStop", "Elicitation", "ElicitationResult", "TeammateIdle",
                          "PreCompact", "PostCompact", "Interrupt", "Stop", "StopFailure", "SessionEnd"])
        #expect(HooksLifecycle.firingOrder([:], registry: ["claude"]) == HooksLifecycle.commonEvents)
    }

    @Test("the strip draws the six common events and every other event that has a Hook, in firing order, each with its state")
    func strip() {
        let list = Self.model()
        #expect(list.nodes.map(\.event) == ["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "Notification", "Interrupt", "Stop"])
        let byEvent = Dictionary(uniqueKeysWithValues: list.nodes.map { ($0.event, $0) })
        #expect(byEvent["PreToolUse"]?.mark == .critical && byEvent["PreToolUse"]?.count == 3)
        #expect(byEvent["PostToolUse"]?.mark == .attention)
        #expect(byEvent["Notification"]?.mark == .empty && byEvent["Notification"]?.count == 0)
        #expect(byEvent["PreToolUse"]?.spoken == "PreToolUse: 3 Hooks, one is dead")
        #expect(byEvent["PostToolUse"]?.spoken == "PostToolUse: 2 Hooks, one is failing")
        #expect(byEvent["Notification"]?.spoken == "Notification: 0 Hooks")
    }

    @Test("under a CLI pick each node counts that CLI's Hooks, the rows a press on it shows; the events drawn stay the same")
    func stripFollowsTheCLIPick() {
        let all = Self.model()
        let codex = Self.model(view: HooksViewState(cli: "codex"))
        #expect(codex.nodes.map(\.event) == all.nodes.map(\.event), "the strip keeps its shape (FE-L1)")
        let byEvent = Dictionary(uniqueKeysWithValues: codex.nodes.map { ($0.event, $0) })
        // PreToolUse holds two Claude Code Hooks (one dead) and one of Codex: Codex's node is 1 and not critical.
        #expect(byEvent["PreToolUse"]?.count == 1 && byEvent["PreToolUse"]?.mark == .plain)
        #expect(byEvent["PostToolUse"]?.count == 0 && byEvent["PostToolUse"]?.mark == .empty)
        for node in codex.nodes {
            let shown = Self.model(view: HooksViewState(event: node.event, cli: "codex"))
            #expect(shown.visible.count == node.count, "\(node.event): the node's number is the rows shown (FE-D3)")
        }
    }

    @Test("an event and CLI pick that leave no row say so in the table; rows, a search miss and no pick draw no such line")
    func emptyPick() {
        #expect(Self.model().noMatch == nil)
        #expect(Self.model(view: HooksViewState(event: "Notification")).noMatch == "No Hook fires on Notification.")
        #expect(Self.model(view: HooksViewState(event: "Stop", cli: "codex")).noMatch == "No Codex Hook fires on Stop.")
        #expect(Self.model(view: HooksViewState(event: "Stop")).noMatch == nil, "Stop has a Hook")
        let claudeOnly = Self.sample.filter { $0.cli == .claude }
        #expect(Self.model(claudeOnly, view: HooksViewState(cli: "codex")).noMatch == "Codex has no Hooks.")
    }

    @Test("Space ticks the selected Hook while it is shown and the page may write it; never a Codex or project Hook")
    func spaceTicks() {
        let list = Self.model()
        #expect(list.spaceTicks("hook::lint@claude") == "hook::lint@claude")
        #expect(list.spaceTicks("hook::cx-guard@codex") == nil, "SpaceVibe writes Hooks only into Claude Code")
        #expect(list.spaceTicks(nil) == nil)
        let stop = Self.model(view: HooksViewState(event: "Stop"))
        #expect(stop.spaceTicks("hook::lint@claude") == nil, "a row the strip hides is never ticked")
    }

    @Test("a dead Hook reads Script missing even with errors in the last 7 days: the missing script is why it fails")
    func deadBeforeFailing() {
        let hooks = [Self.hook("gone", dead: true, cells: ["claude": Self.runs(12, errors: 5, week: [1, 1, 1, 0, 0, 1, 1]), "codex": .missing])]
        let list = Self.model(hooks)
        let row = list.row("hook::gone@claude")
        #expect(row?.errorsLastWeek == 5)
        #expect(row?.statusLine == HooksStatusLine(tone: .critical, text: "Script missing"))
        #expect(row?.subLine(foldsStatus: true) == "Script missing")
        #expect(list.nodes.first { $0.event == "PreToolUse" }?.mark == .critical)
    }

    // MARK: Hero and rows

    @Test("the hero equals the dead or never ran rows, the group head and the sidebar value")
    func heroEqualsRows() {
        let list = Self.model()
        let world = FrameWorld(snapshot: FrameTestData.snapshot(Self.loadout(Self.sample)), now: FrameTestData.now)
        let figure = world.figure(for: .hooks, loading: [], failed: [])
        // lint and notify dead; prompt and the project's lint-p never ran.
        #expect(list.deadOrNeverRan.count == 4)
        #expect(list.hero == .value("4", unit: nil))
        #expect(FrameSidebarValue(figure: figure, page: .hooks).text == "4")
        #expect(list.visible.filter(\.isDeadOrNeverRan).count == 4)
        #expect(list.deadHeadSeverity == .critical)
    }

    @Test("RD46: a Hook both CLIs hold is a row per CLI, each with its own logo, Runs and status; the hero, the head and the sidebar count rows")
    func oneCLIPerRow() throws {
        let shared = [Self.hook("both", event: "Stop", cells: ["claude": Self.runs(0), "codex": Self.codexUM]),
                      Self.hook("both", cli: .codex, event: "Stop", cells: ["claude": Self.runs(0), "codex": Self.codexUM])]
        let list = Self.model(Self.sample + shared)
        let stop = try #require(list.stages.first { $0.stage == "Stop" })
        #expect(stop.rows.map(\.id) == ["hook::notify@claude", "hook::both@claude", "hook::both@codex"])
        #expect(stop.rows.map(\.cli) == ["claude", "claude", "codex"])
        #expect(list.holder(of: stop.rows[2])?.name == "Codex")
        #expect(list.row("hook::both@claude")?.status == .neverRan && list.row("hook::both@codex")?.status == .unmeasurable)
        let world = FrameWorld(snapshot: FrameTestData.snapshot(Self.loadout(Self.sample + shared)), now: FrameTestData.now)
        #expect(list.hero == .value("5", unit: nil) && list.deadOrNeverRan.count == 5)
        #expect(FrameSidebarValue(figure: world.figure(for: .hooks, loading: [], failed: []), page: .hooks).text == "5")
        #expect(HooksRowWording.spoken(stop.rows[2], cli: "Codex") == "both.sh, Stop, Codex, No run log")
    }

    @Test("RD-R10: with ~/.codex unreadable a Claude Code-only Never ran Hook still counts (the mock's error state reads 3, not 2)")
    func unreadableCodexKeepsNeverRan() {
        let hooks = Self.sample.filter { $0.cli == .claude }.map { hook -> CoreInventoryHook in
            var copy = hook
            copy.cliCells?["codex"] = .unknown
            return copy
        }
        let list = Self.model(hooks)
        #expect(list.row("hook::prompt@claude")?.status == .neverRan)
        #expect(list.deadOrNeverRan.map(\.id).sorted() == ["hook:/w/payments-web:lint-p@claude", "hook::lint@claude", "hook::notify@claude", "hook::prompt@claude"])
        #expect(list.unreadable.map(\.id) == ["codex"])
        #expect(Set(list.suggested) == ["hook::lint@claude", "hook::notify@claude", "hook::prompt@claude"])
    }

    @Test("scanning: skeleton only, no judged row, no Select Suggested; the strip counts the rows read, none before the first read")
    func scanningShowsNoRows() {
        let scanning = Self.model(usage: .scanning)
        #expect(scanning.phase == .scanning && scanning.visible.isEmpty && scanning.suggested.isEmpty && scanning.tickable.isEmpty)
        #expect(scanning.nodes.first { $0.event == "PreToolUse" }?.count == 3)
        #expect(scanning.hasToolbarControls && !scanning.hasRemoveSelected)
        let first = Self.model(loading: [.loadout])
        #expect(first.nodes.isEmpty && first.visible.isEmpty)
    }

    @Test("a page that could not read its Hooks draws no strip of zeros and no search")
    func failedHasNoStripOrSearch() {
        let failed = Self.model(failed: [.loadout])
        #expect(failed.nodes.isEmpty && !failed.hasToolbarControls)
        #expect(!Self.model([]).hasToolbarControls && Self.model().hasToolbarControls)
    }

    @Test("the zebra follows the mock's group: the head row and each stage caption are children too")
    func zebra() {
        let list = Self.model()
        let steps = list.stripedStages.map { $0.rows.map(\.isStriped) }
        // th 1, SessionStart 2, load 3 (striped), UserPromptSubmit 4, prompt 5 (striped), PreToolUse 6, lint 7, guard 8, cx-guard 9 …
        #expect(steps[0] == [true])
        #expect(steps[1] == [true])
        #expect(steps[2] == [true, false, true])
    }

    @Test("the Status column folds below the mock's 940 main column, measured as the window less the sidebar and a docked inspector")
    func statusFolds() {
        #expect(HooksListModel.foldsStatus(listWidth: 720, windowMeasured: true))
        #expect(!HooksListModel.foldsStatus(listWidth: 1040, windowMeasured: true))
        #expect(!HooksListModel.foldsStatus(listWidth: 0, windowMeasured: false))
    }

    @Test("rows group by lifecycle stage in firing order at 2 and at 10 CLIs: one shape")
    func groupsByStage() {
        for registry in [FrameTestData.registry, FrameTestData.registry(count: 10)] {
            let list = Self.model(registry: registry)
            #expect(list.stages.map(\.stage) == ["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "Interrupt", "Stop"])
            #expect(list.stages.first { $0.stage == "PreToolUse" }?.rows.map(\.id) == ["hook::lint@claude", "hook::guard@claude", "hook::cx-guard@codex"])
            #expect(list.visible.count == 9)
        }
    }

    @Test("a Hook is named by the script it runs; the sub-line names the project or says Every event")
    func names() {
        let list = Self.model()
        #expect(list.row("hook::guard@claude")?.label == "guard.py")
        #expect(list.row("hook::guard@claude")?.subLine(foldsStatus: false) == "Every event")
        #expect(list.row("hook:/w/payments-web:lint-p@claude")?.subLine(foldsStatus: false) == "Project · payments-web")
        #expect(list.row("hook::lint@claude")?.subLine(foldsStatus: true) == "Script missing")
        #expect(list.row("hook::format@claude")?.subLine(foldsStatus: true) == "14 errors · 7 days")
    }

    @Test("the Runs and Status cells: counted bar, zero for dead and never ran, Unmeasurable for Codex, failing first")
    func cells() throws {
        let list = Self.model()
        let guardRow = try #require(list.row("hook::guard@claude"))
        #expect(guardRow.runs == .count(1204, share: 1))
        #expect(guardRow.statusLine == HooksStatusLine(tone: .quiet, text: "6 errors, none in 7 days"))
        #expect(list.row("hook::format@claude")?.statusLine == HooksStatusLine(tone: .attention, text: "14 errors · 7 days"))
        #expect(list.row("hook::load@claude")?.statusLine.text == "120 ms avg")
        #expect(list.row("hook::lint@claude")?.runs == .zero)
        #expect(list.row("hook::lint@claude")?.statusLine == HooksStatusLine(tone: .critical, text: "Script missing"))
        #expect(list.row("hook::prompt@claude")?.statusLine.text == "Never ran")
        #expect(list.row("hook::cx-guard@codex")?.runs == .unmeasurable)
        #expect(list.row("hook::cx-guard@codex")?.statusLine.text == "No run log")
        #expect(RunsCell.spoken(.zero) == "0 runs" && RunsCell.spoken(.count(1204, share: 1)) == "1,204 runs")
    }

    @Test("failing means errors in the last 7 days: lifetime errors without a week never count (RD26)")
    func failingIsSevenDays() {
        let hooks = [Self.hook("old", cells: ["claude": Self.runs(40, errors: 9), "codex": .missing])]
        let list = Self.model(hooks)
        #expect(list.row("hook::old@claude")?.errorsLastWeek == nil)
        #expect(list.row("hook::old@claude")?.statusLine.tone == .quiet)
        #expect(list.nodes.first { $0.event == "PreToolUse" }?.mark == .plain)
    }

    @Test("a dead Hook with runs in the logs shows them (inventory.md: counted like any other)")
    func deadWithRuns() {
        let list = Self.model([Self.hook("gone", dead: true, cells: ["claude": Self.runs(3), "codex": .missing])])
        #expect(list.row("hook::gone@claude")?.runs == .count(3, share: 1))
        #expect(list.row("hook::gone@claude")?.status == .dead)
    }

    // MARK: Writes offered

    @Test("only Claude Code Hooks outside projects and plugins are writable; Codex, project and plugin rows offer nothing")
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
            // Copy Command only: no write.
            #expect(!row.isWritable && HooksFrame.actions(for: row, state: state, toasts: toasts).map(\.id) == [HooksFrame.copyID])
            #expect(HooksRemoval.write([row], registry: list.registry) == nil)
        }
        let actions = HooksFrame.actions(for: list.row("hook::lint@claude")!, state: state, toasts: toasts)
        #expect(actions.map(\.title) == ["Remove from Claude Code", "Copy Command"] && actions[0].isDestructive)
        #expect(actions[1].shortcut == .copyCommand && HooksFrame.rowButtons(actions).map(\.id) == ["remove"])
        // A Hook that runs gets the quiet Remove, a dead or Never ran one the red tint (the mock's `rmBtn`).
        #expect(HooksFrame.buttonKind(actions[0]) == .destructive)
        let running = HooksFrame.actions(for: list.row("hook::guard@claude")!, state: state, toasts: toasts)
        #expect(!running[0].isDestructive && HooksFrame.buttonKind(running[0]) == .quiet)
        #expect(FrameRowAction.conflicts(in: actions).isEmpty)
    }

    @Test("nothing is pre-selected; Select N Suggested ticks the dead and never ran Claude Code rows, not projects or new ones")
    func suggested() {
        let hooks = Self.sample + [Self.hook("fresh", event: "Stop", cells: ["claude": Self.runs(0, note: "Added today: may be too new for the logs."), "codex": .missing])]
        var view = HooksViewState()
        let list = Self.model(hooks, view: view)
        #expect(list.view.ticked.isEmpty && list.removal.isEmpty)
        #expect(Set(list.suggested) == ["hook::lint@claude", "hook::notify@claude", "hook::prompt@claude"])
        view = view.togglingAll(list.suggested)
        let ticked = Self.model(hooks, view: view)
        #expect(ticked.allSuggestedTicked && ticked.removal.count == 3)
        #expect(HooksFrame.removeSelectedTitle(ticked.removal.count) == "Remove 3")
        #expect(HooksFrame.removeSelectedTitle(0) == "Select rows to remove")
        #expect(view.togglingAll(list.suggested).ticked.isEmpty)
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

    @Test("a filter clears the ticks, and a tick the filter hides never reaches a removal")
    func filters() {
        let view = HooksViewState().toggling("hook::lint@claude").toggling("hook::notify@claude")
        let stopOnly = Self.model(view: HooksViewState(ticked: view.ticked, event: "Stop"))
        #expect(stopOnly.removal.map(\.id) == ["hook::notify@claude"])
        #expect(stopOnly.subtitle == "Stop only")
        #expect(view.filtering(event: "Stop").ticked.isEmpty)
        #expect(view.filtering(cli: "codex").ticked.isEmpty)
        let codex = Self.model(view: HooksViewState(cli: "codex"))
        #expect(codex.visible.map(\.id) == ["hook::cx-guard@codex", "hook::cx-int@codex"])
        #expect(codex.hero == .value("4", unit: nil))
    }

    @Test("the lines under the table name the CLIs with no Hooks and the CLIs without Hooks")
    func notes() {
        let claudeOnly = Self.model(Self.sample.filter { $0.cli == .claude })
        #expect(claudeOnly.noHooks.map(\.id) == ["codex"] && claudeOnly.notSupported.isEmpty)
        let ten = Self.model(registry: FrameTestData.registry(count: 10))
        #expect(ten.notSupported.map(\.id) == ["cli3", "cli5", "cli7", "cli9"])
        #expect(ten.noHooks.map(\.id) == ["cli2", "cli4", "cli6", "cli8"])
        #expect(ten.cliOptions.filter { !$0.isSupported }.map(\.cli.id) == ["cli3", "cli5", "cli7", "cli9"])
    }

    // MARK: States

    @Test("each state: the first read and the scan are scanning, a failed read is failed, no Hook is empty")
    func phases() {
        #expect(Self.model(loading: [.loadout]).phase == .scanning)
        #expect(Self.model(loading: [.loadout]).hero == .scanning)
        let scanning = Self.model(usage: .scanning)
        #expect(scanning.phase == .scanning && !scanning.all.isEmpty)
        #expect(Self.model(failed: [.loadout]).phase == .failed("No hook file could be read."))
        #expect(Self.model(failed: [.loadout]).hero == .unmeasurable)
        let empty = Self.model([])
        #expect(empty.phase == .empty && empty.nodes.isEmpty && empty.hero == .value("0", unit: nil))
        #expect(Self.model().phase == .normal)
    }

    @Test("an unreadable Codex hook file names Codex in the banner and never as No Hooks")
    func unreadable() {
        let hooks = Self.sample.filter { $0.cli == .claude }.map { hook -> CoreInventoryHook in
            var copy = hook
            copy.cliCells?["codex"] = .unknown
            return copy
        }
        let list = Self.model(hooks)
        #expect(list.unreadable.map(\.id) == ["codex"])
        #expect(list.noHooks.isEmpty)
    }

    @Test("the worst case: a 4.8M-run Hook, a long command, a right-to-left label and 60 rows keep one shape")
    func worstCase() {
        let long = "python3 ~/.claude/hooks/guard.py --deny 'rm -rf' --deny 'git push --force' --log ~/Library/Logs/claude-guard/guard.jsonl"
        var hooks = [Self.hook("big", command: long, cells: ["claude": Self.runs(4_830_112, week: [0, 0, 0, 0, 0, 0, 1]), "codex": .missing])]
        hooks += (0..<60).map { Self.hook("h\($0)", event: Self.claudeEvents[$0 % 17], cells: ["claude": Self.runs($0), "codex": .missing]) }
        let list = Self.model(hooks)
        #expect(list.row("hook::big@claude")?.label == "guard.py")
        #expect(list.row("hook::big@claude")?.runs == .count(4_830_112, share: 1))
        #expect(NumberWording.compactCount(4_830_112) == "4.8M")
        #expect(list.visible.count == 61)
        #expect(list.nodes.count == 17)
    }

    // MARK: Writes

    @Test("removals are one loadout.removeMany write naming only Claude Code members; the control shows pending at its button")
    func writes() throws {
        let shared = [Self.hook("both", cells: ["claude": Self.runs(0), "codex": Self.codexUM]),
                      Self.hook("both", cli: .codex, cells: ["claude": Self.runs(0), "codex": Self.codexUM])]
        let list = Self.model(Self.sample + shared)
        let lint = list.row("hook::lint@claude")!, notify = list.row("hook::notify@claude")!
        #expect(HooksRemoval.write([lint], registry: list.registry)?.control == "hooks:remove:hook::lint@claude")
        #expect(HooksRemoval.write([lint, notify], registry: list.registry)?.control == HooksRemoval.selectedControl)
        // RD46: a key both CLIs hold is two rows, one per CLI; only Claude Code's is removed.
        let both = try #require(list.row("hook::both@claude"))
        #expect(both.cli == "claude" && both.removalIDs == ["claude:hook:both"])
        let codex = try #require(list.row("hook::both@codex"))
        #expect(codex.cli == "codex" && codex.readOnly == .notClaudeCode && codex.removalIDs.isEmpty && codex.runs == .unmeasurable)
    }

    @Test("one Hook removes at once with Undo (Hooks never ask); a refusal is the core's sentence")
    func removeOne() async throws {
        let core = FrameFakeCore()
        core.loadout = Self.loadout(Self.sample)
        let toasts = ToastCenter(announce: false)
        let model = FrameModel(core: core, toasts: toasts, route: FrameRoute(page: .hooks))
        await model.store.start()
        let list = HooksListModel.from(model.store, view: HooksViewState())
        let write = try #require(HooksRemoval.write([list.row("hook::lint@claude")!], registry: list.registry))
        #expect(await model.writes.perform(write))
        #expect(core.count("loadout.removeMany") == 1)
        #expect(core.sent["loadout.removeMany"] == "[\"claude:hook:lint\"]")
        // The mock's sentence: the kind, and the file a Hook removal edits.
        #expect(toasts.current?.message == "Removed Hook lint.sh from Claude. settings.json was edited")
        #expect(toasts.canUndoByKey)

        core.writeResult = .failure(CoreError("Couldn’t remove lint.sh: ~/.claude/settings.json changed since SpaceVibe read it. Nothing changed.", status: 409))
        #expect(await model.writes.perform(write) == false)
        #expect(toasts.current?.tone == .danger)
        #expect(toasts.current?.message.hasPrefix("Couldn’t remove lint.sh") == true)
    }

    @Test("Remove N selected is one write and one Undo for every ticked row shown")
    func removeSelected() async throws {
        let core = FrameFakeCore()
        core.loadout = Self.loadout(Self.sample)
        let toasts = ToastCenter(announce: false)
        let model = FrameModel(core: core, toasts: toasts, route: FrameRoute(page: .hooks))
        await model.store.start()
        let list = HooksListModel.from(model.store, view: HooksViewState().togglingAll(["hook::lint@claude", "hook::notify@claude", "hook::cx-guard@codex"]))
        #expect(list.removal.map(\.id) == ["hook::lint@claude", "hook::notify@claude"])
        let write = try #require(HooksRemoval.write(list.removal, registry: list.registry, control: HooksRemoval.selectedControl))
        #expect(await model.writes.perform(write))
        #expect(core.count("loadout.removeMany") == 1)
        #expect(core.sent["loadout.removeMany"].map { $0.contains("claude:hook:lint") && $0.contains("claude:hook:notify") } == true)
        #expect(toasts.current?.message == "Removed 2 Hooks from Claude. settings.json was edited")
    }

    @Test("the page state is one per frame model and drops a removed row's tick and selection")
    func pageState() async throws {
        let core = FrameFakeCore()
        core.loadout = Self.loadout(Self.sample)
        let model = FrameModel(core: core, toasts: ToastCenter(announce: false), route: FrameRoute(page: .hooks))
        await model.store.start()
        let state = HooksPageState.of(model)
        #expect(HooksPageState.of(model) === state)
        state.toggle("hook::lint@claude")
        model.router.select("hook::lint@claude")
        state.pressNode("Stop")
        #expect(state.view.event == "Stop" && state.view.ticked.isEmpty)
        state.pressNode("Stop")
        #expect(state.view.event == nil)
        state.toggle("hook::lint@claude")
        let list = HooksListModel.from(model.store, view: state.view)
        state.remove(list.row("hook::lint@claude")!)
        for _ in 0..<200 where !state.view.ticked.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
        #expect(state.view.ticked.isEmpty)
        #expect(model.router.route.selection == nil)
    }

    @Test("the inspector's facts: runs, a missing script, errors in 7 days and in all, the file, a project's scope")
    func inspector() {
        let list = Self.model()
        let format = list.row("hook::format@claude")!
        let facts = HooksInspectorFacts.facts(format, cli: list.holder(of: format), now: FrameTestData.now)
        #expect(facts.first { $0.key == "Runs" }?.value == "812")
        #expect(facts.first { $0.key == "Errors" }?.value == "14 in 7 days · 14 of 812 runs in all")
        #expect(facts.first { $0.key == "Average" }?.value == "214 ms")
        #expect(HooksInspectorFacts.headline(format, cli: list.holder(of: format)) == "PostToolUse · Claude") // FrameTestData names a CLI by its capitalized id
        let lint = list.row("hook::lint@claude")!
        #expect(HooksInspectorFacts.facts(lint, cli: nil, now: FrameTestData.now).contains(InspectorFact(key: "Script", value: "File is missing")))
        let codex = list.row("hook::cx-guard@codex")!
        #expect(HooksInspectorFacts.facts(codex, cli: list.holder(of: codex), now: FrameTestData.now).first?.value
                == "Unmeasurable: Codex logs no Hook runs")
        let project = list.row("hook:/w/payments-web:lint-p@claude")!
        #expect(HooksInspectorFacts.facts(project, cli: nil, now: FrameTestData.now).last?.value == "Project payments-web, read-only here")
    }
}
