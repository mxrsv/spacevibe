import Foundation
import Testing
@testable import SpaceVibe

/// The engine the panel's write tests talk to: the shot data's skills at two agents, a log of every write, and a Keep list that
/// `findings.keep` fills, as the core's would.
final class PanelFakeCore: UnservedCore, @unchecked Sendable {
    let registry = EquipShotData.registry(count: 2)
    private let lock = NSLock()
    private var _writes: [String] = []
    private var _kept: [String] = []
    var writes: [String] { lock.withLock { _writes } }
    let rows: CoreLoadoutRows

    override init() {
        rows = EquipShotData.loadout(.skill, specs: EquipShotData.skills, registry: EquipShotData.registry(count: 2), now: Date())
    }

    private func write(_ line: String) -> CoreJournalEntry {
        lock.withLock { _writes.append(line) }
        return FrameTestData.entry("e\(writes.count)")
    }

    override func clisRegistry() async throws -> CoreRegistryResult { CoreRegistryResult(clis: registry) }
    override func loadoutRows() async throws -> CoreLoadoutRows { rows }
    override func usageScan(progress: (@Sendable (CoreUsageProgress) -> Void)?) async throws -> CoreUsageResult {
        let cli = CoreCLITotals(skill: [:], agent: [:], hook: [:])
        let window = CoreLogWindow(files: 0, oldest: nil, newest: nil)
        return CoreUsageResult(totals: CoreUsageTotals(claude: cli, codex: cli), sessions: CoreUsageSessions(claude: 0, codex: 0),
                               windows: CoreUsageWindows(claude: window, codex: window), files: 0)
    }
    override func journalHistory() async throws -> CoreJournalHistory { CoreJournalHistory(entries: []) }
    override func findingsKept() async throws -> CoreKeptFindings { CoreKeptFindings(kept: lock.withLock { _kept }) }
    override func findingsKeep(id: String) async throws -> CoreEntryResult {
        lock.withLock { _kept.append(id) }
        return CoreEntryResult(entry: write("keep \(id)"))
    }
    override func loadoutCopyTo(id: String, targets: [String]) async throws -> CoreCopyToResult {
        CoreCopyToResult(entry: write("copyTo \(id) \(targets)"), alsoReaders: [])
    }
    override func loadoutRemoveFrom(id: String, clis: [String]) async throws -> CoreRemoveFromResult {
        CoreRemoveFromResult(entry: write("removeFrom \(id) \(clis)"), lost: clis, stillHave: [])
    }
    override func journalUndo(id: String) async throws -> CoreUndoResult {
        lock.withLock { _writes.append("undo \(id)") }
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

    private func setUp() async -> (PanelFakeCore, FrameModel, EquipPageState, SkillsPageState, ToastCenter) {
        let core = PanelFakeCore()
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

    @Test("Close clears the selection and the first-row rule rests until a row is chosen")
    func close() async {
        let (_, model, state, page, _) = await setUp()
        page.choose("skill::commit-helper", in: state)
        #expect(model.router.route.selection == "skill::commit-helper" && page.opensOnFirstRow)
        page.close(state)
        #expect(model.router.route.selection == nil && !page.opensOnFirstRow)
        page.choose("skill::lint-fixer", in: state)
        #expect(model.router.route.selection == "skill::lint-fixer" && page.opensOnFirstRow)
    }
}
