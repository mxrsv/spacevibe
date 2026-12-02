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
        // Without a readers map the removal goes agent by agent over the agents shown: the note no longer says every reader loses it.
        #expect(model.note == "The skills are removed from the agents shown here. Undo brings them back.")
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

    // MARK: Skills that share a folder with a ticked one (F1, F2)

    /// A link to the claude copy of pdf-extract under another name (`link`), or a plugin's or a project's member that reaches the
    /// same folder: another row whose file is the ticked skill's, which the core removes with it and requires to be named.
    struct Link {
        var name = "pdf-link"
        var owner = "link"
        var scope = CoreInventoryScope.global
        var project: String?
        var removable = true
    }

    static func loadout(links: [Link]) -> CoreLoadoutRows {
        var rows = D.loadout(.skill, specs: D.skills, registry: D.registry(count: 2), now: EquipListModelTests.now)
        let source = rows.items.first { $0.id == "claude:skill:pdf-extract" }!
        for link in links {
            var item = source
            item.id = "claude:skill:\(link.name)"
            item.name = link.name
            item.entry = link.name
            item.owner = link.owner
            item.removable = link.removable
            item.scope = link.scope
            item.project = link.project
            item.key = "skill:\(link.project ?? ""):\(link.name)"
            item.path = "~/.claude/skills/\(link.name)"
            // Its folder entry is the same table row and it ends at the same file.
            rows.items.append(item)
        }
        return rows
    }

    @Test("a ticked skill that a link points to says which skill goes with it, and the totals count it")
    func alsoRemovesALink() {
        let model = Self.review(["pdf-extract"], loadout: .some(Self.loadout(links: [Link()])))
        let entry = model.entries[0]
        #expect(entry.alsoRemoves == ["pdf-link"] && entry.also == "Also removes pdf-link")
        // Claude Code's folder, ~/.agents/skills, and the link: three folders go, two skills, and one is ticked.
        #expect(entry.folders == 3 && model.folderTotal == 3)
        #expect(model.count == 1 && model.otherSkills == 1 && model.removeCount == 2)
        #expect(model.subline == "1 skill selected" && model.removeTitle == "Remove 2 skills")
        #expect(model.note == "3 folders will be removed. Every agent that reads them loses the skill. Undo brings them back.")
    }

    @Test("two links: both are named, each skill once, and ticking the link as well does not count it twice")
    func alsoRemovesTwoLinks() {
        let loadout = Self.loadout(links: [Link(), Link(name: "pdf-copy")])
        let model = Self.review(["pdf-extract"], loadout: .some(loadout))
        #expect(model.entries[0].also == "Also removes pdf-link and pdf-copy")
        #expect(model.otherSkills == 2 && model.removeTitle == "Remove 3 skills")
        let both = Self.review(["pdf-extract", "pdf-link"], loadout: .some(loadout))
        #expect(both.entries.map(\.name).contains("pdf-link") && both.otherSkills == 1, "pdf-link is ticked, pdf-copy is not")
        #expect(both.removeCount == 3 && both.folderTotal == 4)
        // A link takes only itself: its own review row names nothing else.
        #expect(both.entries.first { $0.name == "pdf-link" }?.alsoRemoves == [])
    }

    @Test("a skill nothing links to names nothing else, and the button counts the ticked skills")
    func noLinkNoNote() {
        let model = Self.review(["pdf-extract", "changelog-writer"])
        #expect(model.entries.allSatisfy { $0.also == nil } && model.otherSkills == 0 && model.removeTitle == "Remove 2 skills")
        #expect(PerCLISheetModel.alsoRemovesText(["a", "b", "c"]) == "Also removes a, b and c")
    }

    @Test("the per-agent sheet of a skill names the skills its removal also takes, once an agent is ticked")
    func sheetNamesLinks() {
        let list = EquipListModelTests.model(.skills, loadout: .some(Self.loadout(links: [Link()])))
        var sheet = EquipSheetState(mode: .remove, rowIDs: ["skill::pdf-extract"])
        func model() -> PerCLISheetModel { EquipSheet.model(sheet, rows: list.all, kind: .skills, clis: list.clis) }
        #expect(model().alsoRemoves.isEmpty && model().alsoRemovesWarning == nil, "nothing ticked: nothing is taken yet")
        sheet.ticked = ["claude"]
        #expect(model().alsoRemoves == ["pdf-link"] && model().alsoRemovesWarning == "Also removes pdf-link.")
        // The same removal of a skill nothing links to says nothing.
        sheet = EquipSheetState(mode: .remove, rowIDs: ["skill::changelog-writer"], ticked: ["claude"])
        #expect(EquipSheet.model(sheet, rows: list.all, kind: .skills, clis: list.clis).alsoRemovesWarning == nil)
    }

    @Test("a skill whose removal would take a project's link or a plugin's member cannot be ticked, with the reason")
    func reachBlocksTicking() {
        let project = Self.ranked(loadout: .some(Self.loadout(links: [Link(scope: .project, project: "~/work/payments-web", removable: false)])))
        let projectRow = project.rows.first { $0.name == "pdf-extract" }!
        #expect(SkillsSelectModel.tick(projectRow) == .projectLink && !SkillsSelectModel.tick(projectRow).canTick)
        #expect(SkillsSelectModel.Tick.projectLink.help == "A project links to this skill: remove the link in the project first")
        #expect(SkillsSelectModel.reachBlock(projectRow) == .projectLink)
        let plugin = Self.ranked(loadout: .some(Self.loadout(links: [Link(owner: "design-kit", removable: false)])))
        let pluginRow = plugin.rows.first { $0.name == "pdf-extract" }!
        #expect(SkillsSelectModel.tick(pluginRow) == .pluginLink && SkillsSelectModel.Tick.pluginLink.help?.contains("plugin") == true)
        // Asked for anyway, it is left out of the review: no call would be made for it.
        let model = SkillsSelectModel.make(project, ticked: ["skill::pdf-extract", "skill::changelog-writer"], registry: D.registry(count: 2))
        #expect(model.entries.map(\.name) == ["changelog-writer"] && model.otherSkills == 0)
        // The link row itself reaches nothing else, and a skill nothing links to is as before.
        let link = project.rows.first { $0.name == "pdf-link" }!
        #expect(SkillsSelectModel.reachBlock(link) == nil && SkillsSelectModel.tick(link) == .project)
        #expect(SkillsSelectModel.tick(project.rows.first { $0.name == "changelog-writer" }!) == .ok)
    }

    @Test("a removable link of the user's own is not a block: the skill can be ticked and the link goes with it")
    func ownLinkIsNoBlock() {
        let ranked = Self.ranked(loadout: .some(Self.loadout(links: [Link()])))
        let row = ranked.rows.first { $0.name == "pdf-extract" }!
        #expect(SkillsSelectModel.tick(row) == .ok && SkillsSelectModel.reachBlock(row) == nil)
    }

    // MARK: The panel and the idle list (F2, F7, F8)

    @Test("the panel's Remove is not the filled action, and carries the reason, for a skill whose removal the core would refuse")
    func panelRemoveBlocked() {
        let blocked = Self.ranked(loadout: .some(Self.loadout(links: [Link(scope: .project, project: "~/work/payments-web", removable: false)])))
        let row = blocked.rows.first { $0.name == "pdf-extract" }!
        #expect(row.isReadyToDecide, "the tile still counts it: it never ran")
        let model = SkillPanelModel.make(row, kept: [], now: EquipListModelTests.now)
        #expect(model.leading == [.remove(isFilled: false), .keep])
        #expect(model.removeBlock == "A project links to this skill: remove the link in the project first")
        let open = Self.ranked().rows.first { $0.name == "pdf-extract" }!
        let free = SkillPanelModel.make(open, kept: [], now: EquipListModelTests.now)
        #expect(free.leading == [.remove(isFilled: true), .keep] && free.removeBlock == nil)
        // The idle list's Remove carries the same reason.
        let idle = SkillsIdleModel.make(blocked, kept: [], now: EquipListModelTests.now)
        #expect(idle.neverRan.first { $0.name == "pdf-extract" }?.removeBlock == model.removeBlock)
        #expect(idle.neverRan.first { $0.name == "changelog-writer" }?.removeBlock == nil)
    }

    @Test("a project's skill says its project in the panel's sub-line and by a glyph's help; a user skill does not")
    func projectName() {
        let ranked = Self.ranked()
        let project = ranked.rows.first { $0.name == "checkout-flows" }!
        #expect(project.isProject && project.projectName == "payments-web")
        #expect(SkillPanelModel.subline(project) == "Skill \u{00B7} never used \u{00B7} project payments-web")
        #expect(SkillsRankedRow.projectHelp(project.projectName) == "Belongs to project payments-web")
        #expect(SkillsRankedRow.projectHelp(nil) == "Belongs to a project" && SkillsRankedRow.projectHelp("") == "Belongs to a project")
        #expect(project.spoken.contains("Belongs to project payments-web"))
        let user = ranked.rows.first { $0.name == "pdf-extract" }!
        #expect(!user.isProject && user.projectName == nil && !user.spoken.contains("Belongs to"))
        #expect(!SkillPanelModel.subline(user).contains("project"))
    }

    // MARK: A write still running (F6)

    @Test("a ticked skill with a write running makes the review busy: Remove is disabled and says why")
    func busyReview() {
        let ranked = Self.ranked()
        let free = SkillsSelectModel.make(ranked, ticked: ["skill::pdf-extract", "skill::changelog-writer"], registry: D.registry(count: 2))
        #expect(!free.isBusy && free.canRemove && free.removeButtonHelp == SkillsSelectModel.removeHelp)
        let busy = SkillsSelectModel.make(ranked, ticked: ["skill::pdf-extract", "skill::changelog-writer"], registry: D.registry(count: 2),
                                          busy: ["skill::changelog-writer"])
        #expect(busy.isBusy && !busy.canRemove && busy.removeButtonHelp == "A change to one of these skills is still running.")
        #expect(busy.removeTitle == "Remove 2 skills", "the title still counts what is ticked")
        // A busy skill that is not ticked changes nothing.
        let other = SkillsSelectModel.make(ranked, ticked: ["skill::pdf-extract"], registry: D.registry(count: 2), busy: ["skill::changelog-writer"])
        #expect(!other.isBusy && other.canRemove)
    }
}
