import Foundation
import Testing
@testable import SpaceVibe

/// The redesign's Agents page (MC-R4, MC-R18; ND20, ND32): the model the page draws, the questions it asks before a write and the
/// writes it sends, and `clis.*` through `CoreClient` against the real core.
@Suite("Agents page")
struct AgentsScreenModelTests {
    private static let registry = AgentsFrameShots.ten
    private static let home = "/Users/someone"

    private static func state(found: Set<String>, pinned: [String], untracked: Set<String> = []) -> CoreAgentsState {
        var state = CoreAgentsState.firstLaunch(registry, found: found, pinned: pinned)
        for index in state.agents.indices {
            state.agents[index].skills = "\(home)/.\(state.agents[index].id)/skills"
            if untracked.contains(state.agents[index].id) { state.agents[index].tracked = false }
        }
        return state
    }

    private static func model(_ state: CoreAgentsState?, source: FrameSourceState? = .ready) -> AgentsScreenModel {
        AgentsScreenModel.make(registry: registry, state: state, sourceState: source, home: home)
    }

    /// The mock's `agents-config`: seven found, Goose not tracked, five pinned.
    private static let full = model(state(found: ["claude", "codex", "antigravity", "cursor", "opencode", "copilot", "goose"],
                                          pinned: ["claude", "codex", "antigravity", "cursor", "opencode"], untracked: ["goose"]))

    @Test("the pills count All 10, On this Mac 7, Tracked 6, Pinned 5, Not found 3, and each keeps its own rows")
    func pills() {
        let m = Self.full
        #expect(AgentsScreenModel.Filter.allCases.map { m.count($0) } == [10, 7, 6, 5, 3])
        #expect(m.rows(.pinned).map(\.id) == ["claude", "codex", "opencode", "cursor", "antigravity"], "registry order in the table")
        #expect(m.pinned.map(\.id) == ["claude", "codex", "antigravity", "cursor", "opencode"], "pinned order in the panel")
        #expect(m.rows(.notFound).map(\.id) == ["qwen", "cline", "droid"])
        #expect(m.rows(.all, query: FrameSearchQuery("cursor")).map(\.id) == ["cursor"])
        #expect(m.rows(.all, query: FrameSearchQuery("goose/skills")).map(\.id) == ["goose"], "the folder is searched too")
        #expect(m.foundCount == 7 && m.trackedCount == 6 && m.notFoundCount == 3 && m.isFull)
    }

    @Test("the Pinned cell: a badge with the place, Pin (suggested only while fewer than five are pinned), Track to pin, nothing")
    func pinCells() {
        let m = Self.full
        #expect(m.row("antigravity")?.pin == .pinned(3))
        #expect(m.row("copilot")?.pin == .pin(isSuggested: false), "five are pinned: Pin asks which one it replaces")
        #expect(m.row("goose")?.pin == .trackToPin)
        #expect(m.row("qwen")?.pin == AgentsScreenModel.PinCell.none)
        let room = Self.model(Self.state(found: ["claude", "codex", "cursor"], pinned: ["claude"]))
        #expect(room.row("cursor")?.pin == .pin(isSuggested: true), "a found agent is never pinned by itself; the page suggests it")
    }

    @Test("a not-found agent has no folder and no switch; the folder shows the home as ~")
    func rows() {
        let m = Self.full
        #expect(m.row("qwen")?.folder == nil && m.row("qwen")?.isTracked == false)
        #expect(m.row("codex")?.folder == "~/.codex/skills")
        #expect(m.trackPress("qwen") == .none, "no switch to press")
        #expect(m.row("codex")?.spoken == "Codex, found, tracked, pinned 2")
        #expect(m.row("droid")?.spoken == "Droid, not found")
        #expect(AgentsScreenModel.tilde("/Users/someone2/x", home: "/Users/someone") == "/Users/someone2/x")
        #expect(AgentsScreenModel.tilde("/Users/someone", home: "/Users/someone/") == "~")
    }

    @Test("ND20: a sixth pin asks which one it replaces; stopping tracking a pinned agent asks once; the rest act at once")
    func presses() {
        let m = Self.full
        #expect(m.pinPress("copilot") == .chooseReplacement)
        #expect(m.pinPress("goose") == .none && m.pinPress("claude") == .none, "not tracked, or pinned already: no Pin button")
        #expect(m.trackPress("codex") == .confirmUntrack(position: 2))
        #expect(m.trackPress("copilot") == .untrack && m.trackPress("goose") == .track)
        let room = Self.model(Self.state(found: ["claude", "codex"], pinned: ["claude"]))
        #expect(room.pinPress("codex") == .pin)
    }

    @Test("reordering: a drop takes the target's place; Move up and Move down stop at the ends")
    func reorder() {
        let m = Self.full
        #expect(m.order(moving: "opencode", onto: "claude") == ["opencode", "claude", "codex", "antigravity", "cursor"])
        #expect(m.order(moving: "claude", onto: "antigravity") == ["codex", "antigravity", "claude", "cursor", "opencode"])
        #expect(m.order(moving: "codex", by: -1) == ["codex", "claude", "antigravity", "cursor", "opencode"])
        #expect(m.order(moving: "claude", by: -1) == nil && m.order(moving: "opencode", by: 1) == nil)
        #expect(m.order(moving: "claude", onto: "claude") == nil && m.order(moving: "goose", onto: "claude") == nil)
    }

    @Test("before clis.state answers the page is loading; a refusal is its failed state, never an empty list")
    func phases() {
        #expect(Self.model(nil, source: .loading).phase == .loading)
        #expect(Self.model(nil, source: .failed("agents.json could not be read")).phase == .failed("agents.json could not be read"))
        #expect(Self.model(Self.state(found: [], pinned: [])).phase == .normal)
    }

    @Test("the sentences of the two questions and the toasts")
    func wording() {
        #expect(AgentsPageWording.replaceTitle("Copilot CLI", max: 5) == "Five agents are pinned. Which one does Copilot CLI replace?")
        #expect(AgentsPageWording.untrackNote("Codex", position: 2).hasPrefix("Codex is the second pinned agent"))
        #expect(AgentsPageWording.pinned("Copilot CLI", replacing: "Codex") == "Pinned Copilot CLI in place of Codex.")
        #expect(AgentsPageWording.untracked("Codex", wasPinned: true) == "Stopped tracking Codex. It is no longer pinned.")
    }
}

/// The page's presses through the app's one write path, over the frame's fake core.
@Suite("Agents page writes")
@MainActor
struct AgentsScreenWritesTests {
    private func model(_ agents: CoreAgentsState) async -> (FrameModel, AgentsScreenState, FrameFakeCore) {
        let core = FrameFakeCore()
        core.agents = agents
        let model = FrameModel(core: core, toasts: ToastCenter(announce: false), route: FrameRoute(page: .agents))
        await model.store.start()
        return (model, AgentsScreenState.of(model), core)
    }

    private func settle(_ model: FrameModel) async {
        for _ in 0..<200 where model.writes.isPending(FrameWrite.agentsControl) { try? await Task.sleep(for: .milliseconds(5)) }
        for _ in 0..<20 { await Task.yield() }
    }

    @Test("Pin with room pins at once; Pin when full asks, and the answer replaces in place; the store re-reads clis.state")
    func pin() async {
        let registry = FrameTestData.registry
        let (model, state, core) = await model(CoreAgentsState.firstLaunch(registry, pinned: ["claude"]))
        #expect(model.store.world().clis.map(\.id) == ["claude"])
        state.pressPin(state.model().row("codex")!, in: state.model())
        await settle(model)
        #expect(core.sent["clis.pin"] == "codex true -")
        #expect(model.store.world().clis.map(\.id) == ["claude", "codex"], "the pages follow the re-read")

        // A limit of one stands in for five: the next pin must name the one it replaces.
        var full = CoreAgentsState.firstLaunch(registry, pinned: ["claude"])
        full.maxPinned = 1
        core.agents = full
        await model.store.reread([.agents])
        state.pressPin(state.model().row("codex")!, in: state.model())
        #expect(state.question == .replace("codex") && core.count("clis.pin") == 1, "nothing is sent before the answer")
        state.replace(state.model().row("codex")!, with: state.model().row("claude")!)
        await settle(model)
        #expect(state.question == nil && core.sent["clis.pin"] == "codex true claude")
        #expect(model.store.world().clis.map(\.id) == ["codex"])
    }

    @Test("turning tracking off for a pinned agent asks once, then unpins it with the same write; Cancel sends nothing")
    func untrack() async {
        let (model, state, core) = await model(CoreAgentsState.firstLaunch(FrameTestData.registry))
        let codex = state.model().row("codex")!
        state.pressTrack(codex, in: state.model())
        #expect(state.question == .untrack("codex", position: 2) && core.count("clis.track") == 0)
        state.cancelQuestion()
        #expect(state.question == nil && core.count("clis.track") == 0)
        state.pressTrack(codex, in: state.model())
        state.confirmUntrack(codex)
        await settle(model)
        #expect(core.sent["clis.track"] == "codex false")
        let world = model.store.world()
        #expect(world.clis.map(\.id) == ["claude"] && world.trackedNotPinned.isEmpty)
        // Tracking it again acts at once and pins nothing by itself.
        state.pressTrack(state.model().row("codex")!, in: state.model())
        await settle(model)
        #expect(core.sent["clis.track"] == "codex true" && model.store.world().clis.map(\.id) == ["claude"])
        #expect(model.store.world().trackedNotPinned.map(\.id) == ["codex"])
    }

    @Test("a drop reorders with one clis.reorder; Unpin is one clis.pin; an Equipment page with nothing pinned says so")
    func reorderAndUnpin() async {
        let (model, state, core) = await model(CoreAgentsState.firstLaunch(FrameTestData.registry))
        state.reorder(state.model().order(moving: "codex", onto: "claude"))
        await settle(model)
        #expect(core.sent["clis.reorder"] == "[\"codex\", \"claude\"]" && model.store.world().clis.map(\.id) == ["codex", "claude"])
        state.reorder(nil)
        #expect(core.count("clis.reorder") == 1, "a drop that changes nothing sends nothing")
        for id in ["codex", "claude"] {
            state.unpin(state.model().row(id)!)
            await settle(model)
        }
        #expect(model.store.world().clis.isEmpty)
        let skills = FramePageContent.region(.skills, model: model)
        #expect(skills.searchItems == nil && skills.toolbarControls == nil, "the none-pinned state, not the Skills list")
        #expect(model.store.world().figure(for: .agents, loading: [], failed: []) == .count(2, tone: nil))
    }
}

/// What the build review of 2026-11-28 found: the Journal window's Undo, a list the core cannot read, and the agent menus of
/// Hooks, Rules and Activity reaching a tracked agent that is not pinned (MC-R18, ND20).
@Suite("Agents page and the other pages")
@MainActor
struct AgentsAcrossPagesTests {
    /// Claude Code pinned, Codex tracked and not pinned.
    private static let agents = CoreAgentsState.firstLaunch(FrameTestData.registry, pinned: ["claude"])

    @Test("an Undo in the Journal window re-reads clis.state, as the toast's Undo does")
    func journalUndoRereadsAgents() async {
        let model = FrameModel(core: FrameFakeCore(), toasts: ToastCenter(announce: false))
        #expect(FrameWrite.journalSources(model.store).contains(.agents))
    }

    @Test("clis.state never read: every page but Agents says it cannot tell which agents are pinned, never shows every agent")
    func unreadable() async {
        let core = FrameFakeCore()
        core.failing = ["clis.state"]
        let model = FrameModel(core: core, toasts: ToastCenter(announce: false))
        await model.store.start()
        #expect(model.store.snapshot.agents == nil)
        for page in FramePage.allCases where page != .agents {
            let content = FramePageContent.region(page, model: model)
            #expect(content.searchItems == nil && content.toolbarControls == nil && content.primary == nil, "\(page)")
        }
        #expect(AgentsScreenState.of(model).model().phase == .failed("could not read clis.state"))
        // Read once, then refused: the Agents page keeps the last list and says so.
        core.failing = []
        await model.store.reread([.agents])
        core.failing = ["clis.state"]
        await model.store.reread([.agents])
        let stale = AgentsScreenState.of(model).model()
        #expect(stale.phase == .normal && stale.staleFailure == "could not read clis.state")
    }

    @Test("Hooks: the agent menu lists the unpinned tracked agent last and, picked, shows its Hooks")
    func hooks() {
        var codexHook = FrameTestData.hook("b", command: "~/.codex/hooks/b.sh", cells: ["claude": .missing, "codex": FrameTestData.runs(2)])
        codexHook.id = "codex:hook:b"
        codexHook.cli = .codex
        codexHook.file = "/h/.codex/hooks.json"
        var snapshot = FrameSnapshot(registry: FrameTestData.registry, agents: Self.agents)
        snapshot.loadout = FrameTestData.loadout(hooks: [
            FrameTestData.hook("a", cells: ["claude": FrameTestData.runs(1), "codex": .missing]), codexHook,
        ])
        let world = FrameWorld(snapshot: snapshot, now: FrameTestData.now)
        let all = HooksListModel(world: world, loading: [], failed: [], failure: nil, view: HooksViewState(), now: FrameTestData.now)
        #expect(all.all.map(\.cli) == ["claude"], "All shows the pinned agents' Hooks")
        #expect(all.cliOptions.map(\.cli.id) == ["claude", "codex"] && all.cliOptions.map(\.isPinned) == [true, false])
        let codex = HooksListModel(world: world, loading: [], failed: [], failure: nil, view: HooksViewState(cli: "codex"), now: FrameTestData.now)
        #expect(!codex.stages.flatMap(\.rows).isEmpty && codex.stages.flatMap(\.rows).allSatisfy { $0.cli == "codex" })
    }

    @Test("Rules: the picker lists the unpinned tracked agent, Not pinned, and picks it")
    func rules() {
        let world = FrameWorld(snapshot: FrameSnapshot(registry: FrameTestData.registry, agents: Self.agents), now: FrameTestData.now)
        let model = RulesListModel(world: world, states: [:], file: .global, view: RulesViewState(cli: "codex"), figure: .pending)
        #expect(model.cli.id == "codex")
        let entries = CLIMenuEntries.picker(model.cliOptions, chosen: "codex")
        #expect(entries.map(\.id) == ["claude", "codex"] && entries.last?.note == "Not pinned")
    }

    @Test("Rules opens on the first pinned agent with rules, never on Claude Code when it is not pinned")
    func rulesDefault() {
        var agents = CoreAgentsState.firstLaunch(FrameTestData.registry, pinned: ["codex"])
        agents.agents[0].tracked = false
        let world = FrameWorld(snapshot: FrameSnapshot(registry: FrameTestData.registry, agents: agents), now: FrameTestData.now)
        let model = RulesListModel(world: world, states: [:], file: .global, view: RulesViewState(), figure: .pending)
        #expect(model.cli.id == "codex" && !model.isClaudePage)
    }

    @Test("an outside route to a session of the unpinned tracked agent picks that agent in Activity's menu")
    func revealUnpinned() {
        let state = ActivityPageState()
        state.reveal(sessionItemID: "codex:s1", router: FrameRouter(), unpinned: ["codex"])
        #expect(state.scope == "codex")
        state.reveal(sessionItemID: "claude:s2", router: FrameRouter(), unpinned: ["codex"])
        #expect(state.scope == nil, "a pinned agent's session is in All")
    }

    @Test("Activity: All shows the pinned agents' sessions; picking the unpinned tracked agent shows its own")
    func activity() {
        let sessions = [FrameTestData.session("a", cli: .claude, state: .running), FrameTestData.session("b", cli: .codex, state: .waiting)]
        var input = ActivityPageInput(clis: [FrameTestData.registry[0]], unpinned: [FrameTestData.registry[1]], sessions: [sessions[0]],
                                      failures: [], hasReport: true, source: .ready, figure: .count(1, tone: nil), now: FrameTestData.now)
        #expect(ActivityPageData(input).groups.map(\.cli.id) == ["claude"])
        input.scope = "codex"
        input.sessions = sessions
        #expect(ActivityPageData(input).groups.map(\.cli.id) == ["codex"])
    }
}

/// `clis.*` through `CoreClient` against the real core on a fixture home (MC-R18 acceptance: tracked and pinned survive a restart).
@Suite("CoreClient, found, tracked and pinned")
struct CoreClientAgentsTests {
    @Test("clis.state reports the five agents; a pin, an untrack and a reorder survive a new core process; Undo restores", .timeLimit(.minutes(1)))
    func surviveRestart() async throws {
        let fixture = try await CoreFixtureHome.make()
        defer { fixture.remove() }
        let first = try fixture.client()
        let state = try await first.clisState()
        #expect(state.agents.map(\.id) == ["claude", "codex", "opencode", "cursor", "antigravity"] && state.maxPinned == 5)
        let found = state.agents.filter(\.found).map(\.id)
        #expect(found.contains("claude") && found.contains("codex"))
        #expect(state.pinned == found, "first launch: the found agents pinned in registry order")
        let refused = try await #require(throws: CoreError.self) { try await first.clisPin(cli: "gemini", pinned: true, replaces: nil) }
        #expect(refused.status == 400)
        _ = try await first.clisReorder(pinned: Array(state.pinned.reversed()))
        let untracked = try await first.clisTrack(cli: "claude", tracked: false)
        first.shutdown()

        let second = try fixture.client()
        defer { second.shutdown() }
        let after = try await second.clisState()
        #expect(after.pinned == Array(state.pinned.reversed()).filter { $0 != "claude" })
        #expect(after.agents.first { $0.id == "claude" }.map { $0.found && !$0.tracked && !$0.pinned } == true)
        _ = try await second.journalUndo(id: untracked.entry.id)
        #expect(try await second.clisState().pinned == Array(state.pinned.reversed()))
    }
}
