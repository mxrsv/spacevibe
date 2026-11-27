import Foundation
import Testing
@testable import SpaceVibe

/// Select mode of the Skills page (RS-T9; SP-R15, SP-A7): which rows can be ticked, the review rows with their folder and reader
/// counts, the note's totals, the Remove button, and that leaving select mode clears the ticks. Built from the same synthetic
/// skills as the other Skills tests (`EquipShotData`).
@Suite("Skills select model")
struct SkillsSelectModelTests {
    typealias D = EquipShotData

    static func ranked(clis: Int = 2, loadout: CoreLoadoutRows?? = nil) -> SkillsRankedModel {
        let list = EquipListModelTests.model(.skills, clis: clis, loadout: loadout)
        return SkillsRankedModel.make(from: list, kept: [])
    }

    static func review(_ names: [String], clis: Int = 2, loadout: CoreLoadoutRows?? = nil) -> SkillsSelectModel {
        SkillsSelectModel.make(ranked(clis: clis, loadout: loadout), ticked: Set(names.map { "skill::\($0)" }), registry: D.registry(count: clis))
    }

    // MARK: Which rows can be ticked

    @Test("a user skill can be ticked; a plugin's and a project's cannot, each with its reason; a skill still being counted waits")
    func tickable() {
        let ranked = Self.ranked()
        func tick(_ name: String) -> SkillsSelectModel.Tick { SkillsSelectModel.tick(ranked.rows.first { $0.name == name }!) }
        #expect(tick("lint-fixer") == .ok && tick("pdf-extract") == .ok && tick("release-notes") == .ok)
        #expect(tick("brand-voice") == .plugin && tick("figma-sync") == .plugin)
        #expect(tick("checkout-flows") == .project)
        #expect(SkillsSelectModel.Tick.plugin.help == "From a plugin: it can be opened, not removed")
        #expect(SkillsSelectModel.Tick.project.help == "Belongs to a project: change it in the project")
        #expect(SkillsSelectModel.Tick.ok.help == nil && !SkillsSelectModel.Tick.plugin.canTick && !SkillsSelectModel.Tick.project.canTick)
        // Whatever the list says, exactly the rows the Equip page lets a person remove can be ticked (SP-A7).
        let list = EquipListModelTests.model(.skills)
        #expect(Set(ranked.rows.filter { SkillsSelectModel.tick($0) == .ok }.map(\.id)) == Set(list.all.filter(\.isTickable).map(\.id)))
        let counting = SkillsRankedModel.make(from: EquipListModelTests.model(.skills, scanning: true), kept: [])
        let waiting = SkillsSelectModel.tick(counting.rows.first { $0.name == "pdf-extract" }!)
        #expect(waiting == .counting && !waiting.canTick && waiting.help != nil)
    }

    @Test("a ticked id that cannot be ticked is left out of the review: a plugin's skill is never in it")
    func notTickedWhenLocked() {
        let model = Self.review(["pdf-extract", "brand-voice", "checkout-flows", "no-such-skill"])
        #expect(model.entries.map(\.name) == ["pdf-extract"])
    }

    // MARK: The review rows

    @Test("one folder read by one agent: \"1 folder · 1 agent reads it\"")
    func oneFolderOneAgent() {
        // changelog-writer lives in Claude Code's folder only, and with two agents only Claude Code reads that folder.
        let model = Self.review(["changelog-writer"])
        let entry = model.entries[0]
        #expect(entry.folders == 1 && entry.readers == 1 && entry.fact == "1 folder \u{00B7} 1 agent reads it")
    }

    @Test("one folder read by two agents: \"1 folder · 2 agents read it\"")
    func oneFolderTwoAgents() {
        // A third agent, Cursor CLI, reads ~/.claude/skills too.
        let entry = Self.review(["changelog-writer"], clis: 3).entries[0]
        #expect(entry.folders == 1 && entry.readers == 2 && entry.fact == "1 folder \u{00B7} 2 agents read it")
    }

    @Test("two folders: \"2 folders · 2 agents read them\"")
    func twoFolders() {
        // pdf-extract has a copy in Claude Code's folder and one in the shared ~/.agents/skills that Codex reads.
        let entry = Self.review(["pdf-extract"]).entries[0]
        #expect(entry.folders == 2 && entry.readers == 2 && entry.fact == "2 folders \u{00B7} 2 agents read them")
    }

    @Test("two folders and one agent reads them: the verb and the pronoun follow the counts")
    func wording() {
        let one = SkillsSelectModel.Entry(id: "a", name: "a", reach: [], folders: 2, readers: 1)
        #expect(one.fact == "2 folders \u{00B7} 1 agent reads them")
        #expect(SkillsSelectModel.Entry(id: "a", name: "a", reach: [], folders: 3, readers: nil).fact == "3 folders")
    }

    @Test("a row with no folder information says only \"1 skill\", and the note does not count folders")
    func noFolderInformation() {
        var rows = D.loadout(.skill, specs: D.skills, registry: D.registry(count: 2), now: EquipListModelTests.now)
        rows.folders = []
        let model = Self.review(["pdf-extract"], loadout: .some(rows))
        #expect(model.entries[0].folders == nil && model.entries[0].readers == nil && model.entries[0].fact == "1 skill")
        #expect(model.folderTotal == nil)
        #expect(model.note == "Their folders will be removed. Every agent that reads them loses the skill. Undo brings them back.")
        #expect(model.canRemove && model.ids == ["skill::pdf-extract"])
    }

    @Test("the review lists the ticked skills in the list's order, whatever order they were ticked in")
    func listOrder() {
        let model = Self.review(["changelog-writer", "lint-fixer", "pdf-extract"])
        // lint-fixer has sessions (ranked first), then the never-ran ones in the core's order.
        #expect(model.entries.map(\.name) == ["lint-fixer", "pdf-extract", "changelog-writer"])
    }

    // MARK: The note

    @Test("the note totals every folder that goes: two skills in the same shared root are two folders, not one")
    func noteTotals() {
        // pdf-extract: 2 folders (Claude Code's and ~/.agents/skills); changelog-writer: 1 (Claude Code's), in the same root as the first.
        let model = Self.review(["pdf-extract", "changelog-writer"])
        #expect(model.folderTotal == 3)
        #expect(model.note == "3 folders will be removed. Every agent that reads them loses the skill. Undo brings them back.")
        let one = Self.review(["changelog-writer"])
        #expect(one.folderTotal == 1 && one.note == "1 folder will be removed. Every agent that reads it loses the skill. Undo brings it back.")
        #expect(!(model.note ?? "").contains("Trash"))
    }

    // MARK: The words and the button

    @Test("the sub-line and the Remove button follow the count; nothing ticked disables it")
    func buttonAndSubline() {
        let none = Self.review([])
        #expect(none.subline == "Tick the skills to remove." && none.removeTitle == "Remove skills" && !none.canRemove && none.note == nil)
        let one = Self.review(["pdf-extract"])
        #expect(one.subline == "1 skill selected" && one.removeTitle == "Remove 1 skill" && one.canRemove)
        let two = Self.review(["pdf-extract", "changelog-writer"])
        #expect(two.subline == "2 skills selected" && two.removeTitle == "Remove 2 skills" && two.canRemove)
        #expect(SkillsSelectModel.title == "Review removal" && SkillsSelectModel.cancel == "Cancel")
        #expect(SkillsSelectModel.selectButton == "Select" && SkillsSelectModel.doneButton == "Done")
    }

    // MARK: Leaving select mode

    @MainActor
    @Test("leaving select mode, by Done, Cancel or Esc, clears the ticks; Esc outside it does nothing")
    func leavingClearsTicks() {
        let model = FrameModel(core: PanelFakeCore(), toasts: ToastCenter(announce: false), route: FrameRoute(page: .skills))
        let state = EquipPageState.of(model, kind: .skills)
        let page = SkillsPageState.of(model)
        #expect(!page.isSelecting && !page.escape(state))
        // No rows are read in this model (the store was not started), so tick through the view state the page keeps.
        page.toggleSelecting(state)
        #expect(page.isSelecting)
        state.view.ticked = ["skill::pdf-extract", "skill::changelog-writer"]
        page.toggleSelecting(state)
        #expect(!page.isSelecting && state.view.ticked.isEmpty)
        page.toggleSelecting(state)
        state.view.ticked = ["skill::pdf-extract"]
        page.stopSelecting(state)
        #expect(!page.isSelecting && state.view.ticked.isEmpty)
        page.toggleSelecting(state)
        state.view.ticked = ["skill::pdf-extract"]
        #expect(page.escape(state) && !page.isSelecting && state.view.ticked.isEmpty)
    }
}
