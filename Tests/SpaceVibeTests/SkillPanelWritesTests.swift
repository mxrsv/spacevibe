import Foundation
import Testing
@testable import SpaceVibe

/// The engine the panel's write tests talk to: the shot data's skills at two agents, a log of every write, a Keep list that
/// `findings.keep` fills, and rows that change as the core's would: `loadout.removeMany` takes its members out of `loadout.rows`
/// and `journal.undo` puts them back. A test can make a method refuse (`refuse`), which changes nothing, as the core's refusals
/// do (every check comes before the first write).
final class PanelFakeCore: UnservedCore, @unchecked Sendable {
    let registry: [CoreRegistryCLI]
    /// The log window `usage.scan` reports: none until a test sets one.
    let windows: CoreUsageWindows
    private let lock = NSLock()
    private var _writes: [String] = []
    private var _kept: [String] = []
    private var _many: [[String]] = []
    /// The members removed now, and what each journal entry removed (for its Undo).
    private var _removed: Set<String> = []
    private var _entries: [String: Set<String>] = [:]
    private var _refusals: [String: CoreError] = [:]
    private let whole: CoreLoadoutRows
    var writes: [String] { lock.withLock { _writes } }
    /// The ids of every `loadout.removeMany` call that was accepted, in order.
    var removeManyCalls: [[String]] { lock.withLock { _many } }
    /// `loadout.rows` now: every member that is not removed.
    var rows: CoreLoadoutRows {
        lock.withLock {
            var rows = whole
            rows.items = whole.items.filter { !_removed.contains($0.id) }
            return rows
        }
    }

    init(clis: Int = 2, windows: CoreUsageWindows? = nil) {
        let none = CoreLogWindow(files: 0, oldest: nil, newest: nil)
        self.windows = windows ?? CoreUsageWindows(claude: none, codex: none)
        registry = EquipShotData.registry(count: clis)
        whole = EquipShotData.loadout(.skill, specs: EquipShotData.skills, registry: registry, now: Date())
        super.init()
    }

    /// The next call of `method` (`copyTo`, `removeFrom`, `removeMany`, `keep`) answers with this refusal, until `allow`.
    func refuse(_ method: String, _ message: String, status: Int = 409) {
        lock.withLock { _refusals[method] = CoreError(message, status: status) }
    }

    func allow(_ method: String) {
        lock.withLock { _refusals[method] = nil }
    }

    private func check(_ method: String) throws {
        if let refusal = lock.withLock({ _refusals[method] }) { throw refusal }
    }

    private func write(_ line: String) -> CoreJournalEntry {
        lock.withLock { _writes.append(line) }
        return FrameTestData.entry("e\(writes.count)")
    }

    override func clisRegistry() async throws -> CoreRegistryResult { CoreRegistryResult(clis: registry) }
    override func loadoutRows() async throws -> CoreLoadoutRows { rows }
    override func usageScan(progress: (@Sendable (CoreUsageProgress) -> Void)?) async throws -> CoreUsageResult {
        let cli = CoreCLITotals(skill: [:], agent: [:], hook: [:])
        return CoreUsageResult(totals: CoreUsageTotals(claude: cli, codex: cli), sessions: CoreUsageSessions(claude: 0, codex: 0),
                               windows: windows, files: 0)
    }
    override func journalHistory() async throws -> CoreJournalHistory { CoreJournalHistory(entries: []) }
    override func findingsKept() async throws -> CoreKeptFindings { CoreKeptFindings(kept: lock.withLock { _kept }) }
    override func findingsKeep(id: String) async throws -> CoreEntryResult {
        try check("keep")
        lock.withLock { _kept.append(id) }
        return CoreEntryResult(entry: write("keep \(id)"))
    }
    override func loadoutCopyTo(id: String, targets: [String]) async throws -> CoreCopyToResult {
        try check("copyTo")
        return CoreCopyToResult(entry: write("copyTo \(id) \(targets)"), alsoReaders: [])
    }
    override func loadoutRemoveFrom(id: String, clis: [String]) async throws -> CoreRemoveFromResult {
        try check("removeFrom")
        return CoreRemoveFromResult(entry: write("removeFrom \(id) \(clis)"), lost: clis, stillHave: [])
    }
    override func loadoutRemoveMany(ids: [String]) async throws -> CoreRemoveManyResult {
        try check("removeMany")
        let entry = write("removeMany \(ids)")
        lock.withLock {
            _many.append(ids)
            _removed.formUnion(ids)
            _entries[entry.id] = Set(ids)
        }
        return CoreRemoveManyResult(entry: entry, lost: registry.map(\.id))
    }
    override func journalUndo(id: String) async throws -> CoreUndoResult {
        lock.withLock {
            _writes.append("undo \(id)")
            _removed.subtract(_entries[id] ?? [])
        }
        return CoreUndoResult(label: "")
    }
}

/// What the Skills panel writes (RS-T6): Keep is `findings.keep`; an agent's Add and trash are the tile's own presses; Close
/// clears the selection and lets the first-row rule rest. Every write shows its toast with Undo (AR4).
@Suite("Skills panel writes")
@MainActor
struct SkillPanelWritesTests {
    @MainActor
    final class Models {
        var all: [FrameModel] = []
    }

    private let models = Models()

    private func setUp(clis: Int = 2) async -> (PanelFakeCore, FrameModel, EquipPageState, SkillsPageState, ToastCenter) {
        let core = PanelFakeCore(clis: clis)
        let toasts = ToastCenter(announce: false)
        let model = FrameModel(core: core, toasts: toasts, route: FrameRoute(page: .skills))
        await model.store.start()
        model.store.stop()
        models.all.append(model)
        return (core, model, EquipPageState.of(model, kind: .skills), SkillsPageState.of(model), toasts)
    }

    private func row(_ state: EquipPageState, _ name: String) -> SkillsRankedRow { state.ranked().rows.first { $0.name == name }! }

    @Test("Keep calls findings.keep with the row id, shows its toast with Undo, and the skill stops counting as ready to decide")
    func keep() async throws {
        let (core, _, state, _, toasts) = await setUp()
        let before = state.ranked()
        #expect(row(state, "pdf-extract").isReadyToDecide)
        await state.keep(row(state, "pdf-extract").item)?.value
        #expect(core.writes == ["keep skill::pdf-extract"])
        #expect(toasts.current?.message == SkillPanelWording.kept && toasts.undoStack.count == 1)
        let after = state.ranked()
        #expect(!row(state, "pdf-extract").isReadyToDecide, "kept: no longer ready to decide")
        #expect(after.counts.readyToDecide == before.counts.readyToDecide - 1 && after.counts.neverRan == before.counts.neverRan)
        // The panel then offers a kept never-ran skill no Keep and no left Remove.
        let model = SkillPanelModel.make(row(state, "pdf-extract"), kept: state.store?.appliedFacts.findings.kept ?? [], now: Date())
        #expect(model.leading.isEmpty && model.trailing.contains(.remove) && model.subline.hasSuffix("kept"))
    }

    @Test("an agent's Add is the tile's press: copyTo into that agent, with Undo")
    func add() async throws {
        let (core, _, state, _, toasts) = await setUp()
        let item = row(state, "changelog-writer").item
        let model = SkillPanelModel.make(row(state, "changelog-writer"), kept: [], now: Date())
        #expect(model.agents.first { $0.id == "codex" }?.action == .add)
        let toggle = try #require(item.toggles.first { $0.cli.id == "codex" })
        await state.press(toggle, on: item, from: .tile)?.value
        #expect(core.writes == ["copyTo claude:skill:changelog-writer [\"codex\"]"])
        #expect(toasts.current?.message == "Added changelog-writer to Codex" && toasts.undoStack.count == 1)
    }

    @Test("an agent's trash is the tile's press: removeFrom that agent, with Undo")
    func removeFromOneAgent() async throws {
        let (core, _, state, _, toasts) = await setUp()
        let item = row(state, "commit-helper").item
        let model = SkillPanelModel.make(row(state, "commit-helper"), kept: [], now: Date())
        #expect(model.agents.first { $0.id == "claude" }?.action == .remove)
        let toggle = try #require(item.toggles.first { $0.cli.id == "claude" })
        await state.press(toggle, on: item, from: .tile)?.value
        #expect(core.writes == ["removeFrom claude:skill:commit-helper [\"claude\"]"])
        #expect(toasts.current?.message == "Removed commit-helper from Claude Code" && toasts.undoStack.count == 1)
    }

    @Test("Remove and Remove… open the per-agent sheet on this skill only")
    func removeOpensTheSheet() async {
        let (core, _, state, _, _) = await setUp()
        state.openSheet(.remove, rows: [row(state, "pdf-extract").id])
        #expect(state.sheet?.mode == .remove && state.sheet?.rowIDs == ["skill::pdf-extract"] && core.writes.isEmpty)
    }

    @Test("Close clears the selection, which brings the task lists back; a row chosen again selects it")
    func close() async {
        let (_, model, state, page, _) = await setUp()
        // The page opens with nothing selected (RS-T7): no first-row rule selects a row of its own.
        #expect(model.router.route.selection == nil)
        page.choose("skill::commit-helper", in: state)
        #expect(model.router.route.selection == "skill::commit-helper")
        page.close(state)
        #expect(model.router.route.selection == nil)
        page.choose("skill::lint-fixer", in: state)
        #expect(model.router.route.selection == "skill::lint-fixer")
    }

    @Test("a name chosen in the task lists reveals its row: a pill, the agent menu or a search that hides it is reset first")
    func revealResetsFilters() async {
        let (_, model, state, page, _) = await setUp()
        // pdf-extract never ran, so the In use pill hides it: the pill goes back to All.
        page.choosePill(.inUse)
        page.reveal("skill::pdf-extract", in: state)
        #expect(page.pill == .all && model.router.route.selection == "skill::pdf-extract")
        // review-pr is Claude Code only and "pdf" does not match it: the agent menu and the search are reset.
        state.scope("codex")
        model.search.text = "pdf"
        page.reveal("skill::review-pr", in: state)
        #expect(state.view.cli == nil && model.search.text.isEmpty && model.router.route.selection == "skill::review-pr")
        // A row the list already shows changes nothing else.
        page.choosePill(.inUse)
        page.reveal("skill::lint-fixer", in: state)
        #expect(page.pill == .inUse && model.router.route.selection == "skill::lint-fixer")
    }

    @Test("the hidden filter: the link turns it on, any pill turns it off")
    func hiddenFilter() async {
        let (_, _, _, page, _) = await setUp()
        #expect(!page.showsMissing)
        page.showMissing()
        #expect(page.showsMissing)
        page.choosePill(.neverRan)
        #expect(!page.showsMissing && page.pill == .neverRan)
        page.showMissing()
        page.choosePill(.all)
        #expect(!page.showsMissing && page.pill == .all)
    }

    @Test("Add to on one agent is the per-agent Add: copyTo into that agent, with Undo")
    func addToOneAgent() async {
        let (core, _, state, _, toasts) = await setUp()
        let item = row(state, "review-pr").item
        await state.add(item, to: ["codex"])?.value
        #expect(core.writes == ["copyTo claude:skill:review-pr [\"codex\"]"])
        #expect(toasts.current?.message == "Added review-pr to Codex" && toasts.undoStack.count == 1)
    }

    @Test("Add to every agent is one copyTo naming only the agents that cannot read it and that the core writes (Claude Code and Codex); one that reads it is left out")
    func addToAllAgents() async {
        // The real core copies only into Claude Code's and Codex's folders (`loadout.copyTo` refuses any other agent with 400),
        // so the write is judged with those two. The menu with several targets is `SkillsIdleModelTests.addToTwo` and `addToThree`.
        let (core, _, state, _, toasts) = await setUp()
        let item = row(state, "review-pr").item
        await state.add(item, to: ["claude", "codex"])?.value
        #expect(core.writes == ["copyTo claude:skill:review-pr [\"codex\"]"])
        #expect(toasts.undoStack.count == 1)
        #expect(state.add(item, to: ["claude"]) == nil, "Claude Code reads it already: nothing to add, no write")
    }
}
