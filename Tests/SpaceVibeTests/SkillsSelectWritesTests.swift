import Foundation
import Testing
@testable import SpaceVibe

/// Removing several skills from select mode (RS-T9; SP-R15, SP-A5): ticking, the review's Remove as exactly one
/// `loadout.removeMany`, one toast with one Undo that calls `journal.undo` once, and the page afterwards. The engine is
/// `PanelFakeCore`, which logs every write.
@Suite("Skills select writes")
@MainActor
struct SkillsSelectWritesTests {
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

    private func eventually(_ done: () -> Bool) async -> Bool {
        for _ in 0..<400 where !done() { try? await Task.sleep(for: .milliseconds(5)) }
        return done()
    }

    @Test("a click ticks a row only in select mode, and only a row that can be removed")
    func ticking() async {
        let (_, _, state, page, _) = await setUp()
        page.tick("skill::pdf-extract", in: state)
        #expect(state.view.ticked.isEmpty, "outside select mode nothing is ticked")
        page.toggleSelecting(state)
        page.tick("skill::pdf-extract", in: state)
        page.tick("skill::brand-voice", in: state)
        page.tick("skill::checkout-flows", in: state)
        #expect(state.view.ticked == ["skill::pdf-extract"], "a plugin's and a project's skill cannot be ticked")
        page.tick("skill::pdf-extract", in: state)
        #expect(state.view.ticked.isEmpty, "a second click takes the tick off")
        page.tick("skill::pdf-extract", in: state)
        page.untick("skill::pdf-extract", in: state)
        #expect(state.view.ticked.isEmpty)
    }

    @Test("Remove on two ticked skills is exactly one removeMany naming every folder, one undoable toast; Undo calls journal.undo once")
    func removeTwoOneUndo() async throws {
        let (core, model, state, page, toasts) = await setUp()
        page.toggleSelecting(state)
        page.tick("skill::pdf-extract", in: state)
        page.tick("skill::changelog-writer", in: state)
        // What the review says before anything is written (SP-A5): 3 folders, one of them shared by two agents' skills of the others.
        let review = SkillsSelectModel.make(state.ranked(), ticked: state.view.ticked, registry: model.store.snapshot.registry)
        #expect(review.folderTotal == 3 && review.entries.map(\.fact) == ["2 folders \u{00B7} 2 agents read them", "1 folder \u{00B7} 1 agent reads it"])
        #expect(core.writes.isEmpty, "the review writes nothing")

        let task = page.removeTicked(in: state)
        #expect(task != nil && model.writes.isRowBusy("skill::pdf-extract"), "pending before the press returns")
        #expect(page.removeTicked(in: state) == nil, "a second press while it runs starts nothing")
        await task?.value
        #expect(core.writes.count == 1, "exactly one write: \(core.writes)")
        // The whole list of ids the core is given: every member of the two skills and nothing else (the order is the review's, not a contract).
        #expect(core.removeManyCalls.count == 1)
        #expect(core.removeManyCalls[0].sorted() == ["agents:skill:pdf-extract", "claude:skill:changelog-writer", "claude:skill:pdf-extract"])
        #expect(toasts.undoStack.count == 1, "one undoable entry")
        #expect(toasts.current?.message == "Removed 2 Skills from Claude Code and Codex")
        // The page afterwards: select mode ended, the ticks are gone, nothing is selected so the idle lists show.
        #expect(!page.isSelecting && state.view.ticked.isEmpty && model.router.route.selection == nil)

        toasts.undoLast()
        #expect(await eventually { core.writes.count == 2 })
        #expect(core.writes.last == "undo e1" && core.writes.filter { $0.hasPrefix("undo") }.count == 1, "Undo calls journal.undo once, on the one entry")
    }

    @Test("when the core refuses removeMany, the ticks stay, select mode stays on, nothing changes on the page, and the refusal is shown")
    func refusalKeepsTheSelection() async {
        let (core, model, state, page, toasts) = await setUp()
        core.refuse("removeMany", "pdf-extract is one file that Claude Code and Codex read. Nothing was changed.")
        page.toggleSelecting(state)
        page.tick("skill::pdf-extract", in: state)
        page.tick("skill::changelog-writer", in: state)
        let before = state.ranked()
        await page.removeTicked(in: state)?.value
        #expect(core.removeManyCalls.isEmpty && core.writes.isEmpty)
        #expect(page.isSelecting && state.view.ticked == ["skill::pdf-extract", "skill::changelog-writer"], "the ticks stay for another try")
        #expect(toasts.current?.message == "pdf-extract is one file that Claude Code and Codex read. Nothing was changed.")
        #expect(toasts.current?.tone == .danger && toasts.undoStack.isEmpty)
        let after = state.ranked()
        #expect(after.rows.map(\.id) == before.rows.map(\.id) && after.counts == before.counts, "the list and the counts are as they were")
        #expect(!model.writes.isRowBusy("skill::pdf-extract"), "nothing stays pending after a refusal")
        // Another try, once the core allows it, removes them.
        core.allow("removeMany")
        await page.removeTicked(in: state)?.value
        #expect(core.removeManyCalls.count == 1 && !page.isSelecting)
    }

    @Test("after the removal the rows are gone, the tiles and pills count again, and the idle lists show; Undo brings them and the counts back")
    func removalChangesThePageAndUndoRestoresIt() async {
        let (core, model, state, page, toasts) = await setUp()
        let before = state.ranked()
        let idleBefore = SkillsIdleModel.make(before, kept: [], now: Date())
        #expect(before.rows.map(\.name).contains("pdf-extract") && before.rows.map(\.name).contains("changelog-writer"))
        page.toggleSelecting(state)
        page.tick("skill::pdf-extract", in: state)
        page.tick("skill::changelog-writer", in: state)
        await page.removeTicked(in: state)?.value

        let after = state.ranked()
        #expect(!after.rows.map(\.name).contains("pdf-extract") && !after.rows.map(\.name).contains("changelog-writer"))
        #expect(after.rows.count == before.rows.count - 2 && after.counts.installed == before.counts.installed - 2)
        #expect(after.counts.neverRan == before.counts.neverRan - 2 && after.counts.readyToDecide == before.counts.readyToDecide - 2)
        #expect(after.tiles.first?.figure == NumberWording.count(before.counts.installed - 2), "the Installed tile counts again")
        #expect(after.figure(.all) == before.counts.installed - 2 && after.figure(.neverRan) == before.counts.neverRan - 2, "so do the pills")
        // Select mode is off and nothing is selected, so the panel shows its lists, without the removed skills.
        #expect(!page.isSelecting && state.view.ticked.isEmpty && model.router.route.selection == nil)
        let idle = SkillsIdleModel.make(after, kept: [], now: Date())
        #expect(idle.neverRan.count == idleBefore.neverRan.count - 2 && !idle.neverRan.map(\.name).contains("pdf-extract"))
        #expect(state.list().visible.count == before.rows.count - 2, "the list the page draws")

        toasts.undoLast()
        #expect(await eventually { state.ranked().rows.count == before.rows.count })
        let restored = state.ranked()
        #expect(restored.rows.map(\.id) == before.rows.map(\.id), "the same rows in the same order")
        #expect(restored.counts == before.counts && restored.tiles == before.tiles)
        #expect(core.writes.last == "undo e1")
    }

    @Test("a removal that finishes after select mode was left and entered again leaves the new session's ticks alone")
    func lateFinishLeavesTheNewSession() async {
        let (core, _, state, page, _) = await setUp()
        page.toggleSelecting(state)
        page.tick("skill::pdf-extract", in: state)
        let task = page.removeTicked(in: state)
        #expect(task != nil)
        // Done, then Select again, and a different skill is ticked before the first removal's answer arrives.
        page.toggleSelecting(state)
        page.toggleSelecting(state)
        page.tick("skill::changelog-writer", in: state)
        #expect(page.isSelecting && state.view.ticked == ["skill::changelog-writer"])
        await task?.value
        #expect(core.removeManyCalls.count == 1)
        #expect(page.isSelecting && state.view.ticked == ["skill::changelog-writer"], "the new session keeps its mode and its tick")
        // The same session still ends when its own write finishes.
        let own = page.removeTicked(in: state)
        await own?.value
        #expect(!page.isSelecting && state.view.ticked.isEmpty)
    }

    @Test("while a write on a ticked skill runs, the review is busy and Remove starts nothing; it works once that write ends")
    func busyTickedRow() async throws {
        let (core, _, state, page, _) = await setUp()
        // A write started elsewhere on the row: adding changelog-writer to Codex from its panel.
        let item = state.ranked().rows.first { $0.name == "changelog-writer" }!.item
        let toggle = try #require(item.toggles.first { $0.cli.id == "codex" })
        let adding = state.press(toggle, on: item, from: .tile)
        #expect(adding != nil)
        page.toggleSelecting(state)
        page.tick("skill::changelog-writer", in: state)
        let review = state.review(state.ranked())
        #expect(review.isBusy && !review.canRemove && review.removeButtonHelp == "A change to one of these skills is still running.")
        #expect(page.removeTicked(in: state) == nil && core.removeManyCalls.isEmpty && page.isSelecting)
        await adding?.value
        let free = state.review(state.ranked())
        #expect(!free.isBusy && free.canRemove)
        await page.removeTicked(in: state)?.value
        #expect(core.removeManyCalls.count == 1)
    }

    @Test("a plugin's or project's skill is never written: ticking it does nothing, and asking for it directly writes nothing")
    func lockedWritesNothing() async {
        let (core, _, state, page, toasts) = await setUp()
        page.toggleSelecting(state)
        page.tick("skill::brand-voice", in: state)
        #expect(page.removeTicked(in: state) == nil && state.removeEverywhere(["skill::brand-voice", "skill::checkout-flows"]) == nil)
        #expect(core.writes.isEmpty && toasts.undoStack.isEmpty && page.isSelecting)
    }

    @Test("Cancel, Done and Esc leave select mode without a write")
    func leavingWritesNothing() async {
        let (core, _, state, page, _) = await setUp()
        page.toggleSelecting(state)
        page.tick("skill::pdf-extract", in: state)
        page.stopSelecting(state)
        #expect(!page.isSelecting && state.view.ticked.isEmpty && core.writes.isEmpty)
    }
}
