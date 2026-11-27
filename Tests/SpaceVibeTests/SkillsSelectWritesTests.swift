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
        let call = try #require(core.writes.first)
        #expect(call.hasPrefix("removeMany "))
        for member in ["claude:skill:pdf-extract", "agents:skill:pdf-extract", "claude:skill:changelog-writer"] {
            #expect(call.contains("\"\(member)\""), "\(member) is named")
        }
        #expect(toasts.undoStack.count == 1, "one undoable entry")
        #expect(toasts.current?.message == "Removed 2 Skills from Claude Code and Codex")
        // The page afterwards: select mode ended, the ticks are gone, nothing is selected so the idle lists show.
        #expect(!page.isSelecting && state.view.ticked.isEmpty && model.router.route.selection == nil)

        toasts.undoLast()
        #expect(await eventually { core.writes.count == 2 })
        #expect(core.writes == [call, "undo e1"], "Undo calls journal.undo once, on the one entry")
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
