import Foundation
import Testing
@testable import SpaceVibe

/// The engine the Skills and Subagents write tests talk to: the shot data's rows at 2 or 6 CLIs, and a log of every write
/// with what it was sent. A refusal answers 409 on every write.
final class EquipFakeCore: UnservedCore, @unchecked Sendable {
    let registry: [CoreRegistryCLI]
    var refuses = false
    /// A write whose line contains one of these is refused (409), the others answer.
    var refusing: Set<String> = []
    /// Awaited inside every write before it answers: a test holds a write pending with it.
    var onWrite: (@Sendable () async -> Void)?
    private let lock = NSLock()
    private var _writes: [String] = []
    private var _rows: CoreLoadoutRows
    var writes: [String] { lock.withLock { _writes } }
    /// What `loadout.rows` answers; a test sets the world after a write.
    var rows: CoreLoadoutRows {
        get { lock.withLock { _rows } }
        set { lock.withLock { _rows = newValue } }
    }

    init(clis: Int, kind: CoreKind = .skill) {
        registry = EquipShotData.registry(count: clis)
        _rows = EquipShotData.loadout(kind, specs: kind == .skill ? EquipShotData.skills : EquipShotData.subagents, registry: registry,
                                      now: Date())
    }

    private func write(_ line: String) async throws -> CoreJournalEntry {
        lock.withLock { _writes.append(line) }
        if let onWrite { await onWrite() }
        if refuses { throw CoreError("Couldn’t remove commit-helper: ~/.claude/skills changed since SpaceVibe read it. Nothing changed.", status: 409) }
        if refusing.contains(where: line.contains) { throw CoreError("Codex already has it, so nothing was copied.", status: 409) }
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
    override func findingsKept() async throws -> CoreKeptFindings { CoreKeptFindings(kept: kept) }
    private var _kept: [String] = []
    var kept: [String] { lock.withLock { _kept } }
    override func findingsKeep(id: String) async throws -> CoreEntryResult {
        let entry = try await write("keep \(id)")
        lock.withLock { _kept.append(id) }
        return CoreEntryResult(entry: entry)
    }
    override func loadoutCopyTo(id: String, targets: [String]) async throws -> CoreCopyToResult {
        CoreCopyToResult(entry: try await write("copyTo \(id) \(targets)"), alsoReaders: [])
    }
    override func loadoutRemoveFrom(id: String, clis: [String]) async throws -> CoreRemoveFromResult {
        CoreRemoveFromResult(entry: try await write("removeFrom \(id) \(clis)"), lost: clis, stillHave: [])
    }
    override func loadoutRemoveMany(ids: [String]) async throws -> CoreRemoveManyResult {
        CoreRemoveManyResult(entry: try await write("removeMany \(ids)"), lost: ["claude", "opencode"])
    }
    override func journalUndo(id: String) async throws -> CoreUndoResult {
        lock.withLock { _writes.append("undo \(id)") }
        return CoreUndoResult(label: "")
    }
}

/// Holds a fake core's write until the test opens it, so the write is pending while the test presses again.
actor PendingGate {
    private var isOpen = false

    func wait() async {
        while !isOpen { try? await Task.sleep(for: .milliseconds(2)) }
    }

    func open() { isOpen = true }
}

/// Every write path of the Skills and Subagents page, over the fake engine (build-review list, RB-R2): a logo or tile turned
/// on (`loadout.copyTo`), turned off where only that CLI reads the file (`loadout.removeFrom`), a shared file confirmed
/// (`loadout.removeMany` with exactly the members named, or a copy first), the per-CLI sheet (one `loadout.removeMany`, or one
/// `loadout.copyTo` per row), each with its Undo; the refusal paths; and the presses that must write nothing.
@Suite("Skills and Subagents writes")
@MainActor
struct EquipWritesTests {
    /// The page state holds its model weakly (one per frame, dropped with it): the test keeps the model alive.
    @MainActor
    final class Models {
        var all: [FrameModel] = []
    }

    private let models = Models()

    private func setUp(clis: Int = 2, kind: EquipKind = .skills) async -> (EquipFakeCore, FrameModel, EquipPageState, ToastCenter) {
        let core = EquipFakeCore(clis: clis, kind: kind.kind)
        let toasts = ToastCenter(announce: false)
        let model = FrameModel(core: core, toasts: toasts, route: FrameRoute(page: kind.page))
        await model.store.start()
        model.store.stop()
        models.all.append(model)
        return (core, model, EquipPageState.of(model, kind: kind), toasts)
    }

    private func toggle(_ state: EquipPageState, _ id: String, _ cli: String) -> (EquipListRow, CLIToggleState)? {
        guard let row = state.list().row(id), let toggle = row.toggles.first(where: { $0.cli.id == cli }) else { return nil }
        return (row, toggle)
    }

    @Test("an off logo copies into that CLI (copyTo) and the toast offers Undo")
    func turnOn() async throws {
        let (core, _, state, toasts) = await setUp()
        let (row, codex) = try #require(toggle(state, "skill::changelog-writer", "codex"))
        await state.press(codex, on: row, from: .row)?.value
        #expect(core.writes == ["copyTo claude:skill:changelog-writer [\"codex\"]"])
        #expect(toasts.current?.message == "Added changelog-writer to Codex" && toasts.undoStack.count == 1)
    }

    @Test("an on logo whose file only that CLI reads is removed from it (removeFrom), with Undo")
    func turnOff() async throws {
        let (core, _, state, toasts) = await setUp()
        let (row, claude) = try #require(toggle(state, "skill::commit-helper", "claude"))
        await state.press(claude, on: row, from: .row)?.value
        #expect(core.writes == ["removeFrom claude:skill:commit-helper [\"claude\"]"])
        #expect(toasts.current?.message == "Removed commit-helper from Claude Code" && toasts.undoStack.count == 1)
    }

    @Test("the last copy, a via logo and a plugin's logo write nothing")
    func heldLogos() async throws {
        let (core, _, state, _) = await setUp(clis: 6)
        let (last, lastClaude) = try #require(toggle(state, "skill::changelog-writer", "claude"))
        #expect(state.press(lastClaude, on: last, from: .row) == nil)
        let (shared, cursor) = try #require(toggle(state, "skill::commit-helper", "cursor"))
        #expect(state.press(cursor, on: shared, from: .tile) == nil)
        let (plugin, pluginClaude) = try #require(toggle(state, "skill::brand-voice", "claude"))
        #expect(state.press(pluginClaude, on: plugin, from: .row) == nil)
        #expect(core.writes.isEmpty && state.shared == nil)
    }

    @Test("a shared file asks first; Remove for N CLIs removes exactly the members named, in one removeMany")
    func sharedRemove() async throws {
        let (core, _, state, toasts) = await setUp(clis: 6)
        let (row, claude) = try #require(toggle(state, "skill::commit-helper", "claude"))
        #expect(state.press(claude, on: row, from: .row) == nil)
        #expect(core.writes.isEmpty, "nothing is written before the confirmation")
        #expect(state.shared?.anchor == .row && state.shared?.removal.wording.removeTitle == "Remove for 2 CLIs")
        await state.confirmShared(copyFirst: false)?.value
        #expect(core.writes == ["removeMany [\"claude:skill:commit-helper\"]"])
        #expect(state.shared == nil && toasts.current?.message == "Removed commit-helper for Claude Code and opencode")
    }

    @Test("RD56: Copy to …, then remove: the copy first, then the removal, one toast whose one Undo reverts both, newest first")
    func sharedCopyThenRemove() async throws {
        let (core, model, state, toasts) = await setUp(clis: 6)
        let (row, claude) = try #require(toggle(state, "skill::commit-helper", "claude"))
        state.press(claude, on: row, from: .tile)
        let task = state.confirmShared(copyFirst: true)
        #expect(model.writes.isRowBusy(row.id), "pending before the press returns")
        await task?.value
        #expect(core.writes == ["copyTo claude:skill:commit-helper [\"opencode\"]", "removeMany [\"claude:skill:commit-helper\"]"])
        #expect(toasts.undoStack.count == 1)
        #expect(toasts.current?.message == "Copied commit-helper to opencode, then removed it for Claude Code and opencode")
        toasts.undoLast()
        #expect(await eventually { core.writes.count == 4 })
        #expect(core.writes.suffix(2) == ["undo e2", "undo e1"])
    }

    @Test("RD56: Copy to …, then remove with the removal refused: the partial toast keeps one Undo for the copy")
    func sharedCopyThenRemoveRefused() async throws {
        let (core, _, state, toasts) = await setUp(clis: 6)
        core.refusing = ["removeMany"]
        let (row, claude) = try #require(toggle(state, "skill::commit-helper", "claude"))
        state.press(claude, on: row, from: .tile)
        await state.confirmShared(copyFirst: true)?.value
        #expect(toasts.current?.tone == .partial && toasts.undoStack.count == 1)
        #expect(toasts.current?.message == "Copied commit-helper to opencode, but it was not removed: Codex already has it, so nothing was copied.")
    }

    @Test("RD56: Add to… for several rows: one toast, one Undo that reverts every copy, newest first; pending before it returns")
    func sheetAddOneUndo() async {
        let (core, model, state, toasts) = await setUp()
        state.openSheet(.add, rows: ["skill::changelog-writer", "skill::review-pr"])
        state.sheetToggle("codex")
        let task = state.confirmSheet()
        #expect(model.writes.isPending(EquipControl.sheet(.skills)), "pending before the press returns")
        #expect(state.confirmSheet() == nil, "a second press in the same turn starts nothing")
        await task?.value
        #expect(core.writes == ["copyTo claude:skill:changelog-writer [\"codex\"]", "copyTo claude:skill:review-pr [\"codex\"]"])
        #expect(toasts.undoStack.count == 1 && toasts.current?.message == "Added 2 Skills to Codex")
        toasts.undoLast()
        #expect(await eventually { core.writes.count == 4 })
        #expect(core.writes.suffix(2) == ["undo e2", "undo e1"])
    }

    @Test("one busy key per row across pages: a write of the row started elsewhere holds every logo of it")
    func rowBusyAcrossPages() async throws {
        let (core, model, state, _) = await setUp()
        let gate = PendingGate()
        core.onWrite = { await gate.wait() }
        let (row, codex) = try #require(toggle(state, "skill::changelog-writer", "codex"))
        // The Inbox tile's write of the same row (its own control): the Skills logo must wait for it.
        let other = model.writes.start(.copyTo(row.row, targets: ["codex"], registry: model.store.snapshot.registry, control: "tile:\(row.id)"))
        #expect(other != nil && state.isRowBusy(row) && state.pendingToggles(row) == Set(row.toggles.map(\.cli.id)))
        #expect(state.press(codex, on: row, from: .row) == nil)
        await gate.open()
        _ = await other?.value
        #expect(core.writes == ["copyTo claude:skill:changelog-writer [\"codex\"]"] && !state.isRowBusy(row))
    }

    @Test("↑↓ select through the page's own select: a closed panel opens again on the row the keys reach")
    func keysReopenPanel() async {
        let (_, model, state, _) = await setUp()
        model.router.select("skill::commit-helper")
        state.closePanel()
        #expect(model.router.route.selection == nil && state.isPanelClosed)
        let keys = FrameListKeys.selection(router: model.router) { state.select($0) }
        keys.wrappedValue = "skill::review-pr"
        #expect(model.router.route.selection == "skill::review-pr" && !state.isPanelClosed)
    }

    @Test("a refused copy stops before the removal and shows the refusal")
    func sharedCopyRefused() async throws {
        let (core, _, state, toasts) = await setUp(clis: 6)
        core.refuses = true
        let (row, claude) = try #require(toggle(state, "skill::commit-helper", "claude"))
        state.press(claude, on: row, from: .tile)
        await state.confirmShared(copyFirst: true)?.value
        #expect(core.writes == ["copyTo claude:skill:commit-helper [\"opencode\"]"])
        #expect(toasts.current?.tone == .danger && toasts.undoStack.isEmpty)
    }

    @Test("Remove from… in the sheet: one removeMany of every member the ticked CLIs read, then the sheet closes and the ticks go")
    func sheetRemove() async {
        let (core, _, state, toasts) = await setUp(clis: 6)
        state.toggle("skill::commit-helper")
        state.openSheet(.remove, rows: state.list().picked.map(\.id))
        #expect(state.sheet?.ticked.isEmpty == true)
        #expect(state.confirmSheet() == nil, "nothing ticked: the button does nothing")
        state.sheetToggle("claude")
        state.sheetToggle("codex")
        state.sheetToggle("cursor")
        await state.confirmSheet()?.value
        #expect(core.writes == ["removeMany [\"claude:skill:commit-helper\", \"agents:skill:commit-helper\"]"])
        #expect(state.sheet == nil && state.view.ticked.isEmpty && toasts.undoStack.count == 1)
    }

    @Test("Add to… for several rows: one copyTo per row that lacks it; switching mode clears the ticks")
    func sheetAdd() async {
        let (core, _, state, _) = await setUp()
        state.openSheet(.remove, rows: ["skill::changelog-writer", "skill::review-pr", "skill::lint-fixer"])
        state.sheetToggle("claude")
        state.sheetSwitch(.add)
        #expect(state.sheet?.mode == .add && state.sheet?.ticked.isEmpty == true)
        state.sheetToggle("codex")
        await state.confirmSheet()?.value
        #expect(core.writes == ["copyTo claude:skill:changelog-writer [\"codex\"]", "copyTo claude:skill:review-pr [\"codex\"]"])
    }

    @Test("a refused sheet removal shows the refusal with no Undo and still closes the sheet")
    func sheetRefused() async {
        let (core, _, state, toasts) = await setUp()
        core.refuses = true
        state.openSheet(.remove, rows: ["skill::commit-helper"])
        state.sheetToggle("claude")
        await state.confirmSheet()?.value
        #expect(core.writes.count == 1 && toasts.current?.tone == .danger && toasts.undoStack.isEmpty && state.sheet == nil)
    }

    @Test("Select N Suggested shows Never ran first, ticks the suggested rows; pressed again it clears them")
    func selectSuggested() async {
        let (_, _, state, _) = await setUp()
        state.selectSuggested()
        #expect(state.view.filter == .neverRan && state.view.ticked == ["skill::pdf-extract", "skill::changelog-writer"])
        #expect(state.view.isSelecting && state.list().picked.count == 2 && state.list().selectTitle == "Done")
        state.selectSuggested()
        #expect(state.view.ticked.isEmpty)
    }

    @Test("Remove N Folders: one removeMany of the ticked rows' members, nothing before the core answers, then select mode ends")
    func reviewRemove() async {
        let (core, _, state, toasts) = await setUp()
        state.setSelecting(true)
        state.toggle("skill::pdf-extract")
        state.toggle("skill::brand-voice")
        #expect(state.list().picked.map(\.id) == ["skill::pdf-extract"], "a plugin's row is never ticked")
        let task = state.removeTicked()
        #expect(state.isPending(EquipPageState.reviewControl(.skills)) && state.view.isSelecting, "nothing changes before the answer")
        await task?.value
        #expect(core.writes == ["removeMany [\"claude:skill:pdf-extract\", \"agents:skill:pdf-extract\"]"])
        #expect(!state.view.isSelecting && state.view.ticked.isEmpty && toasts.undoStack.count == 1)
    }

    @Test("a refused removal review keeps select mode and its ticks, and shows the refusal with no Undo")
    func reviewRefused() async {
        let (core, _, state, toasts) = await setUp()
        core.refuses = true
        state.review("skill::pdf-extract")
        #expect(state.view.isSelecting && state.view.ticked == ["skill::pdf-extract"])
        await state.removeTicked()?.value
        #expect(state.view.isSelecting && state.view.ticked == ["skill::pdf-extract"])
        #expect(toasts.current?.tone == .danger && toasts.undoStack.isEmpty)
    }

    @Test("Keep on a Never used row writes findings.keep with its row id; a row that ran is never kept")
    func keep() async {
        let (core, _, state, _) = await setUp()
        #expect(state.keep("skill::lint-fixer") == nil)
        await state.keep("skill::pdf-extract")?.value
        #expect(core.kept == ["skill::pdf-extract"])
    }

    @Test("Add To on a Worth adding row copies into the agent picked (copyTo)")
    func addTo() async {
        let (core, _, state, _) = await setUp()
        await state.addTo("skill::review-pr", cli: "codex")?.value
        #expect(core.writes == ["copyTo claude:skill:review-pr [\"codex\"]"])
    }

    @Test("the panel's × leaves nothing selected; the first-row rule waits until a row is picked")
    func closePanel() async {
        let (_, model, state, _) = await setUp()
        let rows = state.list().visible.map(\.id)
        model.router.keepSelection(onPage: .skills, among: rows) { state.select($0) }
        #expect(model.router.route.selection == "skill::lint-fixer")
        state.closePanel()
        model.router.keepSelection(onPage: .skills, among: state.isPanelClosed ? [] : rows) { state.select($0) }
        #expect(model.router.route.selection == nil)
        state.select("skill::review-pr")
        #expect(!state.isPanelClosed)
    }

    @Test("Subagents use the same page: their own words and rows")
    func subagents() async {
        let (_, _, state, _) = await setUp(kind: .subagents)
        let list = state.list()
        #expect(list.kind.noun == "Subagent" && list.figure == .count(EquipShotData.subagents.count, tone: nil))
        #expect(list.all.first?.name == "test-runner" || list.all.first?.name == "code-reviewer")
        #expect(list.neverRan.map(\.name) == ["db-migrator", "api-reviewer"])
    }

    // MARK: RB-V1 build-review findings

    private func eventually(_ done: () -> Bool) async -> Bool {
        for _ in 0..<400 where !done() { try? await Task.sleep(for: .milliseconds(5)) }
        return done()
    }

    @Test("D53: two logos of one row turned off quickly; the second press starts nothing while the first write runs")
    func secondLogoWaits() async throws {
        let (core, _, state, _) = await setUp()
        let gate = PendingGate()
        core.onWrite = { await gate.wait() }
        let (row, claude) = try #require(toggle(state, "skill::sql-explainer", "claude"))
        let codex = try #require(row.toggles.first { $0.cli.id == "codex" })
        #expect(claude.isToggle && codex.isToggle, "two files: neither logo is the last copy before a write")
        let first = state.press(claude, on: row, from: .row)
        #expect(await eventually { core.writes.count == 1 })
        #expect(state.press(codex, on: row, from: .row) == nil, "the row has a write running")
        await gate.open()
        await first?.value
        #expect(core.writes == ["removeFrom claude:skill:sql-explainer [\"claude\"]"])
    }

    @Test("D53: two logos of one row pressed in the same main-actor turn: the row is pending at once, the second starts nothing")
    func twoPressesInOneTurn() async throws {
        let (core, model, state, _) = await setUp()
        let (row, claude) = try #require(toggle(state, "skill::sql-explainer", "claude"))
        let codex = try #require(row.toggles.first { $0.cli.id == "codex" })
        // No await between the presses: the first write's task has not run when the second press is judged.
        let first = state.press(claude, on: row, from: .row)
        #expect(model.writes.isPending(EquipControl.toggle(row.id, "claude")), "pending before the task runs")
        #expect(state.isRowBusy(row))
        let second = state.press(codex, on: row, from: .row)
        #expect(first != nil && second == nil, "the row has a write running")
        await first?.value
        #expect(core.writes == ["removeFrom claude:skill:sql-explainer [\"claude\"]"])
        #expect(!state.isRowBusy(row), "the pending ends with the write")
    }

    @Test("an off logo of a CLI with no folder SpaceVibe copies into is not a toggle: faded, says why, writes nothing")
    func offLogoWithoutCopyTarget() async throws {
        let (core, model, state, _) = await setUp()
        // Codex's skills live only in `~/.agents/skills` here: the engine would refuse a copy into Codex with 409.
        var rows = core.rows
        rows.folders = rows.folders.map { folder in
            var copy = folder
            if copy.ownedBy == "codex" { copy.copyTarget = false }
            return copy
        }
        core.rows = rows
        await model.store.reread([.loadout])
        let (row, codex) = try #require(toggle(state, "skill::changelog-writer", "codex"))
        #expect(codex.presence == .off && codex.hold == .noCopyTarget(folder: "skills"))
        #expect(!codex.isToggle && codex.fade == .disabled && codex.tileFigure == NumberWording.missing)
        #expect(codex.tooltip == "Codex: Off, no skills folder of its own to copy into")
        #expect(state.press(codex, on: row, from: .row) == nil)
        // A logo drawn before the readers map said so is judged again: no Add either.
        let stale = CLIToggleState(cli: codex.cli, presence: .off)
        #expect(EquipToggles.intent(stale, row: row.row, readers: row.readers) == .none)
        #expect(state.press(stale, on: row, from: .row) == nil)
        #expect(core.writes.isEmpty)
    }

    @Test("D53: a logo drawn before a write landed is judged on the world after it: the last copy is not removed")
    func staleLogoUsesPostWriteWorld() async throws {
        let (core, _, state, _) = await setUp()
        let (row, claude) = try #require(toggle(state, "skill::sql-explainer", "claude"))
        let codex = try #require(row.toggles.first { $0.cli.id == "codex" })
        // What the core answers once Claude Code's copy is gone: only Codex's file is left.
        var after = core.rows
        after.items = after.items.filter { $0.id != "claude:skill:sql-explainer" }.map { item in
            guard item.id == "codex:skill:sql-explainer" else { return item }
            var copy = item
            copy.cliCells?["claude"] = .missing
            return copy
        }
        core.rows = after
        await state.press(claude, on: row, from: .row)?.value
        #expect(state.press(codex, on: row, from: .row) == nil, "Codex now holds the last copy: Remove… is the way")
        #expect(core.writes == ["removeFrom claude:skill:sql-explainer [\"claude\"]"])
    }

    @Test("Add to… for several rows: a refused row never stops the rest; one partial toast says Added N of M and why")
    func sheetAddContinuesPastARefusal() async {
        let (core, _, state, toasts) = await setUp()
        core.refusing = ["review-pr"]
        state.openSheet(.add, rows: ["skill::changelog-writer", "skill::review-pr", "skill::api-docs"])
        state.sheetToggle("codex")
        await state.confirmSheet()?.value
        #expect(core.writes == ["copyTo claude:skill:changelog-writer [\"codex\"]", "copyTo claude:skill:review-pr [\"codex\"]",
                                "copyTo claude:skill:api-docs [\"codex\"]"])
        #expect(toasts.current?.message == "Added 2 of 3; 1 refused: Codex already has it, so nothing was copied.")
        #expect(toasts.current?.tone == .partial && toasts.undoStack.count == 1 && state.sheet == nil, "RD56: one Undo for both rows added")
    }

    @Test("Add to… wording: one refused row alone is the refusal; all refused is a refusal; none refused leaves each row's toast")
    func addSummary() {
        #expect(EquipSheet.addSummary(total: 3, refusals: []) == nil)
        #expect(EquipSheet.addSummary(total: 1, refusals: ["No."])?.sentence == "No." && EquipSheet.addSummary(total: 1, refusals: ["No."])?.tone == .danger)
        #expect(EquipSheet.addSummary(total: 2, refusals: ["No.", "No."])?.tone == .danger)
    }

    @Test("Copy to …, then remove: a refused copy says the item was not removed")
    func sharedCopyRefusedSays() async throws {
        let (core, _, state, toasts) = await setUp(clis: 6)
        core.refuses = true
        let (row, claude) = try #require(toggle(state, "skill::commit-helper", "claude"))
        state.press(claude, on: row, from: .tile)
        await state.confirmShared(copyFirst: true)?.value
        #expect(core.writes.count == 1 && toasts.current?.tone == .danger && toasts.undoStack.isEmpty)
        #expect(toasts.current?.message.hasSuffix("Nothing changed. commit-helper was not removed.") == true)
    }

    @Test("RD-R16: Add to… and Remove… on a row each have a menu shortcut the frame does not hold")
    func rowShortcuts() async throws {
        let (_, _, state, _) = await setUp()
        let list = state.list()
        let row = try #require(list.row("skill::sql-explainer"))
        let actions = EquipFrame.actions(for: row, list: list, state: state)
        #expect(actions.map(\.shortcut) == [FrameShortcut.addTo, FrameShortcut.remove])
        #expect(actions.allSatisfy { $0.menuShortcut != nil } && FrameRowAction.conflicts(in: actions).isEmpty)
    }

    @Test("the refused shot's toast names the item and CLI it pressed, never an item the page shows as already on")
    func refusedShotWording() async throws {
        let skills = EquipShotCore(.refused, kind: .skill)
        let rows = try await skills.loadoutRows()
        // changelog-writer lives only in Claude Code's folder: Codex is off for it, so "add it to Codex" is a real press.
        let changelog = rows.items.filter { $0.name == "changelog-writer" }
        #expect(!changelog.isEmpty && changelog.allSatisfy { $0.cliCells?["codex"] == .missing })
        do {
            _ = try await skills.loadoutCopyTo(id: "claude:skill:changelog-writer", targets: ["codex"])
            Issue.record("the refused shot's core accepted a write")
        } catch {
            #expect(AppEnvironment.message(error) == "Couldn\u{2019}t add changelog-writer to Codex: ~/.codex/skills/changelog-writer "
                + "already exists and is not a SpaceVibe copy. Nothing changed.")
        }
        let subagents = EquipShotCore(.refused, kind: .agent)
        do {
            _ = try await subagents.loadoutRemoveFrom(id: "codex:agent:release-captain", clis: ["codex"])
            Issue.record("the refused shot's core accepted a write")
        } catch {
            #expect(AppEnvironment.message(error)
                == "Couldn\u{2019}t remove release-captain: ~/.codex/agents/release-captain changed since SpaceVibe read it. Nothing changed.")
        }
    }

    @Test("the frame region draws Skills and Subagents, not the Not built yet state")
    func region() async {
        let (_, model, _, _) = await setUp()
        for page in [FramePage.skills, .subagents] {
            let content = FramePageContent.region(page, model: model)
            #expect(content.inspector != nil && content.headerButton != nil)
            // The fake holds Skills only: Subagents is the empty state, which has no filter row (the mock's `mid`).
            #expect((content.filters != nil) == (page == .skills))
        }
    }
}

