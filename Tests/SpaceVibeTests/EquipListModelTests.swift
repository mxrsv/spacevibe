import Foundation
import Testing
@testable import SpaceVibe

/// The Skills and Subagents page model (RB-R2): what each state shows, that the hero, the group head and the toolbar count the
/// same rows, the logo states at 2, 6 and 10 CLIs (RD-R11, RD16, RD31, D53; the 6 and 10 CLI data is an illustration, RD42),
/// the tile grid's shape (RD-R12) and the per-CLI sheet's lines and button (RD-R11 "Bulk and Remove…").
@Suite("Skills and Subagents model")
struct EquipListModelTests {
    typealias D = EquipShotData

    static let now = FrameTestData.now

    static func model(_ kind: EquipKind = .skills, specs: [D.Spec]? = nil, clis: Int = 2, view: EquipViewState = EquipViewState(),
                      unreadable: Set<String> = [], scanning: Bool = false, kept: Set<String> = [], loading: Set<FrameSource> = [],
                      loadout override: CoreLoadoutRows?? = nil, failure: String? = nil,
                      pinned: [String] = ["claude", "codex"]) -> EquipListModel {
        let registry = D.registry(count: clis)
        let rows = override ?? D.loadout(kind.kind, specs: specs ?? (kind == .skills ? D.skills : D.subagents), registry: registry, now: now,
                                         unreadable: unreadable, scanning: scanning)
        var snapshot = FrameTestData.snapshot(rows ?? FrameTestData.loadout(), registry: registry)
        if rows == nil { snapshot.loadout = nil }
        var facts = FrameFacts()
        facts.findings.kept = kept
        facts.findings.pinned = pinned
        let world = FrameWorld(snapshot: snapshot, facts: facts, now: now)
        return EquipListModel.make(kind: kind, world: world, loading: loading, failed: failure == nil ? [] : [.loadout], failure: failure,
                                   view: view, now: now)
    }

    static func toggle(_ row: EquipListRow?, _ cli: String) -> CLIToggleState? { row?.toggles.first { $0.cli.id == cli } }

    // MARK: Hero, pills, header

    @Test("the hero counts every installed row (one figure with the sidebar); the tiles count In use, Never used and Worth adding")
    func heroAndTiles() {
        let list = Self.model()
        #expect(list.phase == .normal)
        #expect(list.figure == .count(D.skills.count, tone: nil))
        let figures = list.figures
        #expect(figures.installed == D.skills.count && figures.agents == 2)
        #expect(figures.inUse == list.all.filter { $0.total > 0 }.count && figures.inUse == 11)
        #expect(Set(list.neverRan.map(\.name)) == ["pdf-extract", "changelog-writer", "release-notes", "checkout-flows", "brand-voice"])
        #expect(figures.neverUsed == 5)
        // release-notes is 2 hours old (D63), checkout-flows a project item, brand-voice a plugin's: never suggested.
        #expect(Set(list.suggested) == ["skill::pdf-extract", "skill::changelog-writer"] && figures.readyToDecide == 2)
        // Balance gaps over the pins Claude Code and Codex: used in one, missing in the other, never a plugin or project item.
        #expect(list.worth.map(\.name) == ["review-pr", "db-seed", "api-docs"] && figures.worthAdding == 3)
        #expect(list.row("skill::review-pr")?.gapCLIs == ["codex"] && list.row("skill::db-seed")?.gapCLIs == ["claude"])
        #expect(list.row("skill::figma-sync")?.isWorthAdding == false, "a plugin's item is never offered")
        #expect(list.selectTitle == "Select" && list.canSelect)
    }

    @Test("fewer than two pins: Balance is off, nothing is Worth adding")
    func worthNeedsTwoPins() {
        let list = Self.model(pinned: ["claude"])
        #expect(list.worth.isEmpty && list.figures.worthAdding == 0 && list.all.allSatisfy { !$0.isWorthAdding })
    }

    @Test("pill counts are the rows the agent pick leaves, before the search; each pill keeps its own rows")
    func pillCounts() {
        let list = Self.model()
        #expect(list.filterCount(.all) == D.skills.count)
        #expect(list.filterCount(.inUse) == 11 && list.filterCount(.neverRan) == 5 && list.filterCount(.worthAdding) == 3)
        for filter in EquipFilter.allCases {
            let shown = Self.model(view: EquipViewState(filter: filter))
            #expect(shown.visible.count == list.filterCount(filter) && shown.visible.allSatisfy(filter.keeps))
        }
        let codex = Self.model(view: EquipViewState(cli: "codex"))
        #expect(codex.filterCount(.all) == codex.inScope.count && codex.filterCount(.worthAdding) == 1, "only db-seed: Codex has it")
        #expect(Self.model(scanning: true).filterCount(.all) == nil)
    }

    @Test("a kept row is not suggested; it still never ran")
    func keptNotSuggested() {
        let list = Self.model(kept: ["skill::pdf-extract", "skill::changelog-writer"])
        #expect(list.suggested.isEmpty && list.figures.readyToDecide == 0)
        #expect(list.neverRan.count == 5, "Keep only stops the suggestion; the row still never ran")
        #expect(EquipPanelFacts.offer(list.row("skill::pdf-extract")!, list: list) == .kept)
    }

    @Test("rows are sorted by sessions over the shown CLIs, most first; only used rows are ranked, 1 to 3 wear medals")
    func sortAndRank() {
        let list = Self.model()
        let totals = list.all.map(\.total)
        #expect(totals == totals.sorted(by: >))
        #expect(list.all.first?.name == "lint-fixer" && list.all.first?.total == 67 && list.all.first?.rank == 1)
        let used = list.all.filter(\.isInUse)
        #expect(used.map(\.rank) == used.indices.map { $0 + 1 })
        #expect(list.all.filter { !$0.isInUse }.allSatisfy { $0.rank == nil })
        #expect(RankTile.Medal.forRank(list.all[2].rank) == .bronze && RankTile.Medal.forRank(list.all[3].rank) == .plain)
        #expect(list.row("skill::pdf-extract")?.usage.figure == "0")
        #expect(list.row("skill:~/work/payments-web:checkout-flows")?.usage.figure == "0")
        #expect(Self.model(unreadable: ["codex"]).row("skill::pdf-extract")?.usage.figure == "–", "unknown, never 0")
    }

    @Test("Space ticks the selected row while it is shown and can be ticked; never a read-only row or one the filter hides")
    func spaceTicks() {
        let list = Self.model()
        #expect(list.spaceTicks("skill::pdf-extract") == "skill::pdf-extract")
        #expect(list.spaceTicks("skill::brand-voice") == nil, "a plugin row has no checkbox to tick")
        #expect(list.spaceTicks(nil) == nil && list.spaceTicks("skill::gone") == nil)
        let ran = try? #require(list.all.first { !$0.isNeverRan && $0.isTickable })
        let never = Self.model(view: EquipViewState(filter: .neverRan))
        #expect(ran != nil && never.spaceTicks(ran?.id) == nil, "a row the filter hides is never ticked")
    }

    @Test("Never ran and a CLI pick filter the rows; a new filter clears the ticks")
    func filters() {
        let never = Self.model(view: EquipViewState(filter: .neverRan))
        #expect(never.visible.count == 5 && never.visible.allSatisfy(\.isNeverRan))
        let codex = Self.model(view: EquipViewState(cli: "codex"))
        #expect(codex.visible.allSatisfy { $0.row.presence("codex") == .on })
        #expect(!codex.visible.contains { $0.name == "review-pr" })
        #expect(codex.noMatch == "No Skill is loaded by Codex.")
        #expect(!Self.model(view: EquipViewState(filter: .worthAdding)).visible.contains { !$0.isWorthAdding })
        // `Never ran` over rows that all ran or cannot be judged: never "No Skill is loaded", which would be false.
        let ran = Self.model(view: EquipViewState(filter: .neverRan)).all.filter { $0.row.status == .ran }
        var none = Self.model(view: EquipViewState(filter: .neverRan))
        none.inScope = ran
        #expect(!ran.isEmpty && none.noMatch == "Every Skill loaded by these agents ran.")
        none.inScope = none.all
        #expect(none.noMatch == "Every Skill loaded by these agents ran or is Unmeasurable.")
        none.inScope = []
        #expect(none.noMatch == "No Skill is loaded by these agents.")
        // The model fills it itself: with only rows that ran, `Never ran` shows nothing and says so truthfully.
        let onlyRan = Self.model(specs: Self.D.skills.filter { spec in Self.model().all.contains { $0.name == spec.name && $0.row.status == .ran } },
                                 view: EquipViewState(filter: .neverRan))
        #expect(onlyRan.visible.isEmpty && !onlyRan.inScope.isEmpty && onlyRan.noMatch == "Every Skill loaded by these agents ran.")
        let ticked = EquipViewState(ticked: ["skill::pdf-extract"], isSelecting: true)
        #expect(ticked.filtering(.neverRan).ticked.isEmpty && ticked.scoping("codex").ticked.isEmpty)
        #expect(ticked.filtering(.neverRan).isSelecting, "a pill keeps select mode")
        #expect(ticked.selecting(false) == EquipViewState(), "Done drops every tick")
    }

    @Test("ticks: only the user's own rows shown; the header and the review count the same rows")
    func picked() {
        let view = EquipViewState(ticked: ["skill::pdf-extract", "skill::brand-voice", "skill:~/work/payments-web:checkout-flows", "skill::lint-fixer"])
        let list = Self.model(view: view)
        #expect(list.picked.map(\.name) == ["lint-fixer", "pdf-extract"])
        #expect(Self.model(view: EquipViewState(ticked: view.ticked, isSelecting: true)).selectTitle == "Done")
        #expect(!list.row("skill::brand-voice")!.isTickable && !list.row("skill:~/work/payments-web:checkout-flows")!.isTickable)
        #expect(!list.tickable.contains("skill::brand-voice"))
        // A tick on a row the filter hides is not acted on.
        let hidden = Self.model(view: EquipViewState(filter: .neverRan, ticked: ["skill::lint-fixer"]))
        #expect(hidden.picked.isEmpty)
    }

    @Test("Select N Suggested then pressed again: ticks the suggested rows, then clears them")
    func togglingSuggested() {
        let list = Self.model(view: EquipViewState(filter: .neverRan))
        let once = list.view.togglingAll(list.suggested)
        #expect(once.ticked == Set(list.suggested))
        #expect(once.togglingAll(list.suggested).ticked.isEmpty)
    }

    // MARK: States

    @Test("scanning: every row listed pending, no figure, no rank, no gap, Select disabled, nothing tickable or pressable")
    func scanning() {
        let list = Self.model(view: EquipViewState(filter: .neverRan), scanning: true)
        #expect(list.isScanning && list.phase == .normal)
        #expect(list.visible.count == D.skills.count, "the filter waits for the counts")
        #expect(list.figure == .pending && list.figures == EquipFigures(agentNames: ["Claude Code", "Codex"]))
        #expect(!list.canSelect && list.tickable.isEmpty && list.worth.isEmpty)
        #expect(list.all.allSatisfy { $0.isPending && $0.rank == nil && $0.usage.figure == "–" })
        let commit = list.row("skill::commit-helper")
        #expect(Self.toggle(commit, "claude")?.presence == .on(.pending) && Self.toggle(commit, "claude")?.isToggle == false)
    }

    @Test("empty, loading and failed")
    func phases() {
        let empty = Self.model(specs: [])
        #expect(empty.phase == .empty && !empty.canSelect)
        #expect(empty.emptyTitle == "No Skills installed")
        #expect(Self.model(.subagents, specs: []).emptyText.contains("agents folder"))
        let loading = Self.model(loading: [.loadout], loadout: .some(nil))
        #expect(loading.phase == .loading && loading.figure == .pending)
        let failed = Self.model(loadout: .some(nil), failure: "could not read")
        #expect(failed.phase == .failed("could not read") && failed.figures.installed == nil && !failed.canSelect)
    }

    @Test("an unreadable Codex folder: every Codex cell unknown, never Never ran, never Worth adding")
    func unreadable() {
        let list = Self.model(unreadable: ["codex"])
        #expect(list.unreadable.map(\.id) == ["codex"])
        let pdf = list.row("skill::pdf-extract")
        #expect(pdf?.row.status == .unknown && pdf?.hasUnknown == true && pdf?.isNeverRan == false)
        #expect(Self.toggle(pdf, "codex")?.presence == .unreadable && Self.toggle(pdf, "codex")?.badge == .unknown)
        #expect(list.worth.isEmpty, "a row with an unknown cell is never judged (Balance)")
    }

    // MARK: Logo toggles at 2 CLIs

    @Test("2 CLIs: on, off, last copy by files, Never ran dot on both owners, plugin and project locks")
    func togglesAtTwo() {
        let list = Self.model()
        let commit = list.row("skill::commit-helper")
        #expect(Self.toggle(commit, "claude")?.presence == .on(.sessions(31)) && Self.toggle(commit, "claude")?.isToggle == true)
        let changelog = list.row("skill::changelog-writer")
        #expect(Self.toggle(changelog, "claude")?.hold == .lastCopy && Self.toggle(changelog, "claude")?.isToggle == false)
        #expect(Self.toggle(changelog, "codex")?.presence == .off && Self.toggle(changelog, "codex")?.isToggle == true)
        let pdf = list.row("skill::pdf-extract")
        #expect(Self.toggle(pdf, "claude")?.showsNeverRanDot == true && Self.toggle(pdf, "codex")?.showsNeverRanDot == true)
        #expect(Self.toggle(list.row("skill::brand-voice"), "claude")?.hold == .readOnly(owner: "plugin"))
        #expect(Self.toggle(list.row("skill::brand-voice"), "codex")?.isToggle == false, "a plugin's item cannot be added either")
        #expect(Self.toggle(list.row("skill:~/work/payments-web:checkout-flows"), "claude")?.hold == .readOnly(owner: "project payments-web"))
        // At 2 CLIs no file is shared: turning off never asks (the mock's MOCK.na).
        for row in list.all {
            for state in row.toggles {
                if case .confirm = EquipToggles.intent(state, row: row.row, readers: row.readers) { Issue.record("\(row.name) asks at 2 CLIs") }
            }
        }
        #expect(EquipToggles.intent(Self.toggle(commit, "claude")!, row: commit!.row, readers: commit!.readers) == .removeFrom(cli: "claude"))
        #expect(EquipToggles.intent(Self.toggle(changelog, "codex")!, row: changelog!.row, readers: changelog!.readers) == .add(cli: "codex"))
        #expect(EquipToggles.intent(Self.toggle(changelog, "claude")!, row: changelog!.row, readers: changelog!.readers) == .none)
    }

    // MARK: Many CLIs (illustration, RD42)

    @Test("6 CLIs: via logos are not toggles and carry the link badge; the Never ran dot stays on the owner only")
    func viaAtSix() {
        let list = Self.model(clis: 6)
        let commit = list.row("skill::commit-helper")
        let cursor = Self.toggle(commit, "cursor")
        #expect(cursor?.hold == .via(["Claude Code", "Codex"]) && cursor?.badge == .link && cursor?.isToggle == false)
        #expect(cursor?.presence == .on(.unmeasurable), "Cursor CLI keeps no log: on, never 0")
        #expect(Self.toggle(commit, "copilot")?.presence == .off)
        let pdf = list.row("skill::pdf-extract")
        #expect(Self.toggle(pdf, "amp")?.ownsFile == false && Self.toggle(pdf, "amp")?.showsNeverRanDot == false)
        #expect(Self.toggle(pdf, "claude")?.showsNeverRanDot == true)
        // Amp has no Subagents: Not supported, a dash, never Missing.
        let reviewer = Self.model(.subagents, clis: 6).row("agent::code-reviewer")
        #expect(Self.toggle(reviewer, "amp")?.presence == .notSupported(noun: "Subagents"))
    }

    @Test("6 CLIs: turning off a shared file asks, names every reader, and offers a copy to the CLIs that can keep it")
    func sharedAtSix() throws {
        let list = Self.model(clis: 6)
        let commit = try #require(list.row("skill::commit-helper"))
        let claude = try #require(Self.toggle(commit, "claude"))
        #expect(claude.sharedWith == ["Cursor CLI", "opencode", "Amp"])
        guard case .confirm(let removal) = EquipToggles.intent(claude, row: commit.row, readers: commit.readers) else {
            Issue.record("a shared file must ask")
            return
        }
        #expect(removal.members == ["claude:skill:commit-helper"])
        // Cursor CLI and Amp still read ~/.agents/skills; opencode reads only ~/.claude/skills.
        #expect(removal.losers == ["claude", "opencode"] && removal.savable == ["opencode"])
        #expect(removal.wording.files == ["~/.claude/skills/commit-helper"])
        #expect(removal.wording.removeTitle == "Remove for 2 CLIs")
        #expect(removal.wording.copyTitle == "Copy to opencode first, then remove")
    }

    @Test("2, 6 and 10 CLIs: one toggle per CLI; the strip leaves out the CLIs without the kind; the tile grid never exceeds 3 rows")
    func shapeAtMany() {
        for count in [2, 6, 10] {
            let list = Self.model(clis: count)
            #expect(list.all.allSatisfy { $0.toggles.count == count })
            let supporting = list.clis.filter { $0.supports.supports(.skill) }.count
            #expect(list.all.allSatisfy { EquipFrame.strip($0).count == supporting })
            #expect(CLITileGridLayout.rows(count) <= 3 && CLITileGridLayout.columns(count) == max(3, (count + 2) / 3))
        }
        let ten = Self.model(clis: 10)
        #expect(Self.toggle(ten.row("skill::commit-helper"), "qwen")?.presence == .notSupported(noun: "Skills"))
        #expect(Self.toggle(ten.row("skill::commit-helper"), "antigravity")?.presence == .on(.unmeasurable))
    }

    @Test("worst case at 10 CLIs: long and non-Latin names and huge counts are listed whole, in order, with no lost row")
    func worst() {
        let list = Self.model(specs: D.worst(.skill), clis: 10)
        #expect(list.all.count == D.worst(.skill).count)
        #expect(list.all.first?.name == "Rút trích văn bản từ PDF 📄" && list.all.first?.total == 4_830_113)
        #expect(list.all.first?.usage.share(of: list.maxTotal) == 1 && list.all.first?.rank == 1)
        #expect(NumberWording.compactCount(4_830_113) == "4.8M")
    }

    // MARK: Sheet

    @Test("Remove…: nothing ticked, own folders tickable first, via lines shown and not tickable, the button counts every loser")
    func removeSheet() throws {
        let list = Self.model(clis: 6)
        var sheet = EquipSheetState(mode: .remove, rowIDs: ["skill::commit-helper"])
        let first = EquipSheet.model(sheet, rows: list.all, kind: .skills, clis: list.clis)
        #expect(first.title == "Remove commit-helper from…" && first.ticked.isEmpty && !first.canConfirm)
        #expect(first.lines.map(\.id) == ["claude", "codex", "cursor", "opencode", "amp"])
        #expect(first.lines.filter(\.isTickable).map(\.id) == ["claude", "codex"])
        #expect(first.lines.first { $0.id == "codex" }?.folder == "~/.agents/skills")
        #expect(first.lines.first { $0.id == "claude" }?.otherReaders == ["Cursor CLI", "opencode", "Amp"])
        #expect(first.lines.first { $0.id == "amp" }?.detail == "Via Claude Code and Codex’s folder: removed only with it")
        sheet.ticked = ["claude"]
        let claudeOnly = EquipSheet.model(sheet, rows: list.all, kind: .skills, clis: list.clis)
        #expect(claudeOnly.confirmTitle == "Remove from 2 CLIs" && claudeOnly.sharedWarning == "Shared files: this also removes it for opencode.")
        sheet.ticked = ["claude", "codex"]
        let both = EquipSheet.model(sheet, rows: list.all, kind: .skills, clis: list.clis)
        #expect(both.confirmTitle == "Remove from 5 CLIs")
        let removal = try #require(EquipSheet.removal(sheet, rows: list.all))
        #expect(removal.members == ["claude:skill:commit-helper", "agents:skill:commit-helper"] && removal.rows.map(\.id) == ["skill::commit-helper"])
    }

    @Test("Add to…: only CLIs that lack a row and can take a copy; the copy goes per row")
    func addSheet() {
        let list = Self.model()
        let sheet = EquipSheetState(mode: .add, rowIDs: ["skill::changelog-writer", "skill::review-pr", "skill::lint-fixer"], ticked: ["codex"])
        let model = EquipSheet.model(sheet, rows: list.all, kind: .skills, clis: list.clis)
        #expect(model.lines.map(\.id) == ["codex"] && model.lines[0].itemCount == 2 && model.lines[0].folder == "~/.codex/skills")
        #expect(model.title == "Add 3 Skills to…" && model.confirmTitle == "Add 3 to 1 CLI")
        let steps = EquipSheet.additions(sheet, rows: list.all, order: list.clis.map(\.id))
        #expect(steps.map(\.row.id) == ["skill::changelog-writer", "skill::review-pr"] && steps.allSatisfy { $0.targets == ["codex"] })
    }

    @Test("a row whose file another row reaches is removed with those members, through removeMany")
    func reachesOtherRows() throws {
        // "a" in Claude Code and Codex; "b" is a link in Claude Code's folder to Claude Code's copy of "a".
        let cells: CoreCLICells = ["claude": FrameTestData.sessions(2), "codex": FrameTestData.sessions(1)]
        let item = FrameTestData.item("a", cells: cells, folder: "/h/.claude/skills", realPath: "/h/.claude/skills/a")
        let codex = FrameTestData.item("a", cli: .codex, cells: cells, folder: "/h/.codex/skills", realPath: "/h/.codex/skills/a")
        var other = FrameTestData.item("b", cells: ["claude": FrameTestData.sessions(1), "codex": .missing],
                                       folder: "/h/.claude/skills", realPath: "/h/.claude/skills/a")
        other.owner = "link"
        var rows = FrameTestData.loadout([item, codex, other])
        rows.folders = [FrameTestData.folder("/h/.claude/skills", readBy: ["claude"], ownedBy: "claude"),
                        FrameTestData.folder("/h/.codex/skills", readBy: ["codex"], ownedBy: "codex")]
        let list = Self.model(loadout: rows)
        let row = try #require(list.row("skill::a"))
        let claude = try #require(Self.toggle(row, "claude"))
        #expect(EquipToggles.intent(claude, row: row.row, readers: row.readers) == .removeMembers(cli: "claude", members: ["claude:skill:a", "claude:skill:b"]))
    }

    @Test("without a readers map the only lit logo is the last copy, and a removal goes to the engine per row")
    func noReaders() throws {
        let rows = FrameTestData.loadout([FrameTestData.item("a", cells: ["claude": FrameTestData.sessions(2), "codex": .missing])])
        let list = Self.model(loadout: rows)
        let row = try #require(list.row("skill::a"))
        #expect(row.readers.readers == nil && Self.toggle(row, "claude")?.hold == .lastCopy)
        let sheet = EquipSheetState(mode: .remove, rowIDs: ["skill::a"], ticked: ["claude"])
        #expect(EquipSheet.removal(sheet, rows: list.all) == nil)
        #expect(EquipSheet.removeFromEach(sheet, rows: list.all, order: ["claude", "codex"]).map(\.clis) == [["claude"]])
    }

    // MARK: Panel

    @Test("panel: the sub-line, the stats (Added only when known), one agent row per agent with its source and action")
    func panel() throws {
        let list = Self.model()
        let lint = try #require(list.row("skill::lint-fixer"))
        #expect(EquipPanelFacts.subLine(lint, kind: .skills) == "Skill · most used · editable")
        let stats = EquipPanelFacts.stats(lint, clis: list.clis, now: Self.now)
        #expect(stats.map(\.label) == ["Sessions", "Available in", "Added"] && stats[0].figure == "67" && stats[1].unit == "of 2 agents")
        #expect(EquipPanelFacts.hasSplit(lint))
        let agents = EquipPanelFacts.agents(lint)
        #expect(agents.map(\.id) == ["claude", "codex"] && agents.allSatisfy { $0.action == .remove })
        #expect(agents[0].usage == .sessions(40, top: 40) && agents[1].usage == .sessions(27, top: 40))
        #expect(agents[0].source == .text("own folder"))
        #expect(EquipPanelFacts.openFile(lint) == "~/.claude/skills/lint-fixer/SKILL.md")
        let review = try #require(list.row("skill::review-pr"))
        #expect(EquipPanelFacts.agents(review).last?.action == .add(worth: true), "a Balance gap's Add is violet")
        let changelog = try #require(list.row("skill::changelog-writer"))
        #expect(EquipPanelFacts.agents(changelog).map(\.action) == [.removeLast, .add(worth: false)])
        #expect(!EquipPanelFacts.hasSplit(changelog) && EquipPanelFacts.agents(changelog).allSatisfy { $0.usage == .hidden })
        let brand = try #require(list.row("skill::brand-voice"))
        #expect(EquipPanelFacts.subLine(brand, kind: .skills) == "Skill · never used · from the design-kit plugin")
        #expect(EquipPanelFacts.marker(brand, now: Self.now)?.icon == .lockSimple)
        #expect(EquipPanelFacts.marker(list.row("skill::release-notes")!, now: Self.now)?.icon == .clock)
        #expect(EquipPanelFacts.offer(brand, list: list) == .openOnly)
        #expect(EquipPanelFacts.offer(list.row("skill::release-notes")!, list: list) == .tooNew)
        #expect(EquipPanelFacts.offer(list.row("skill::pdf-extract")!, list: list) == .keepOrRemove)
    }

    @Test("6 CLIs: an agent reading several files says how many; one reading another's folder names it")
    func panelSources() throws {
        let list = Self.model(clis: 6)
        let commit = try #require(list.row("skill::commit-helper"))
        let agents = EquipPanelFacts.agents(commit)
        #expect(agents.first { $0.id == "cursor" }?.source == .copies(2))
        #expect(agents.first { $0.id == "amp" }?.source == .copies(2))
        #expect(agents.first { $0.id == "opencode" }?.source == .path("~/.claude/skills"))
        #expect(agents.first { $0.id == "copilot" }?.source == PanelAgentSource.none)
    }

    @Test("the removal review: folders and readers per row, the note says where they go and who loses them")
    func review() throws {
        let list = Self.model()
        let pdf = try #require(list.row("skill::pdf-extract"))
        #expect(EquipPanelFacts.reviewLine(pdf) == "2 folders · 2 agents read them")
        #expect(EquipPanelFacts.removeTitle([pdf]) == "Remove 2 Folders")
        #expect(EquipPanelFacts.reviewNote([pdf], kind: .skills)
            == "2 folders go to SpaceVibe’s own trash for 30 days. Claude Code and Codex lose it. ⌘Z brings it back.")
        let changelog = try #require(list.row("skill::changelog-writer"))
        #expect(EquipPanelFacts.reviewLine(changelog) == "1 folder · 1 agent read it")
        #expect(EquipPanelFacts.removeTitle([pdf, changelog]) == "Remove 3 Folders")
    }

    // MARK: Subagents (sibling-page rules, mock S36 to S49)

    @Test("Subagents: Never ran and In one agent only replace Never used and Worth adding; no Balance gap is marked")
    func subagentPills() throws {
        let list = Self.model(.subagents)
        #expect(EquipKind.subagents.filters == [.all, .inUse, .neverRan, .oneAgentOnly])
        #expect(EquipFilter.neverRan.title(.subagents) == "Never ran" && EquipFilter.neverRan.title(.skills) == "Never used")
        #expect(list.all.allSatisfy { !$0.isWorthAdding } && list.worth.isEmpty)
        let figures = list.figures
        #expect(figures.agentNames == ["Claude Code", "Codex"] && figures.neverUsed == 2 && figures.neverRanReadOnly == 1)
        // code-reviewer is the one in both agents; api-reviewer, a project row, has no copy.
        #expect(figures.oneAgentOnly == 6 && figures.oneAgentCopyable == 5)
        let both = try #require(list.row("agent::code-reviewer"))
        #expect(list.filterCount(.oneAgentOnly) == 6 && !both.isOneAgentOnly)
        #expect(EquipListCard.unsupportedNote(list) == nil)
        #expect(EquipListCard.unsupportedNote(Self.model(.subagents, clis: 6)) == "Amp: subagents not supported yet")
        #expect(EquipListCard.unsupportedNote(Self.model(clis: 10)) == nil, "Skills draws no foot")
    }

    @Test("Subagents panel: in use for every used row, Installed in, no source, a lock on a read-only agent, Copy to the other")
    func subagentPanel() throws {
        let list = Self.model(.subagents)
        let top = try #require(list.row("agent::test-runner"))
        #expect(EquipPanelFacts.subLine(top, kind: .subagents) == "Subagent · in use · editable")
        #expect(EquipPanelFacts.stats(top, kind: .subagents, clis: list.clis, now: Self.now)[1].label == "Installed in")
        #expect(!EquipPanelFacts.hasSplit(top, kind: .subagents) && EquipPanelFacts.hasSplit(top))
        let agents = EquipPanelFacts.agents(top, kind: .subagents)
        #expect(agents.allSatisfy { $0.source == .none } && agents.map(\.action) == [.removeLast, .add(worth: false)])
        #expect(EquipPanelFacts.copyTargets(top, kind: .subagents).map(\.name) == ["Codex"])
        #expect(EquipPanelFacts.removeHelp(top) == "Remove from Claude Code")
        let both = try #require(list.row("agent::code-reviewer"))
        #expect(EquipPanelFacts.hasSplit(both, kind: .subagents) && EquipPanelFacts.removeHelp(both) == "Remove from both")
        let project = try #require(list.all.first { $0.name == "api-reviewer" })
        #expect(EquipPanelFacts.subLine(project, kind: .subagents) == "Subagent · never ran · project ledger-api · read-only")
        #expect(EquipPanelFacts.agents(project, kind: .subagents).first?.action == .locked)
        #expect(EquipPanelFacts.neverRanLine(project, now: Self.now) == "project ledger-api")
    }
}
