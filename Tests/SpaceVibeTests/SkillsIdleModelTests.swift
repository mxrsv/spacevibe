import Foundation
import Testing
@testable import SpaceVibe

/// The Skills panel with nothing selected (RS-T7; SP-R9): which skills each task list holds and in what order, which mark or
/// buttons a never-ran row gets, the "Add to" label and menu, the "see all" count and its filter, and the lines of an empty list.
/// Built from the same synthetic skills as the ranked model's tests (`EquipShotData`).
@Suite("Skills idle panel model")
struct SkillsIdleModelTests {
    typealias D = EquipShotData
    typealias Spec = EquipShotData.Spec
    static let now = EquipListModelTests.now

    static func idle(specs: [Spec]? = nil, clis: Int = 2, kept: Set<String> = [], scanning: Bool = false) -> SkillsIdleModel {
        SkillsIdleModel.make(SkillsRankedModelTests.ranked(specs: specs, clis: clis, kept: kept, scanning: scanning), kept: kept, now: now)
    }

    // MARK: The lists

    @Test("Never ran holds every skill that never ran, plugin and project ones too, in the list's order; its count is the tile's")
    func neverRanList() {
        let ranked = SkillsRankedModelTests.ranked()
        let model = SkillsIdleModel.make(ranked, kept: [], now: Self.now)
        #expect(Set(model.neverRan.map(\.name)) == ["pdf-extract", "changelog-writer", "release-notes", "checkout-flows", "brand-voice"])
        #expect(model.neverRan.map(\.id) == ranked.rows.filter(\.isNeverRan).map(\.id), "the ranked list's own order")
        #expect(model.neverRan.count == ranked.counts.neverRan && model.neverRanCount == "5 skills")
        #expect(model.neverRanLine == nil)
    }

    @Test("Worth adding holds the skills the model calls worth adding, most used first")
    func worthList() {
        let specs = [Spec(name: "b-mid", description: "d", claude: 25), Spec(name: "a-top", description: "d", claude: 90),
                     Spec(name: "c-low", description: "d", claude: 21), Spec(name: "d-under", description: "d", claude: 19)]
        let model = Self.idle(specs: specs)
        #expect(model.worth.map(\.name) == ["a-top", "b-mid", "c-low"] && model.worth.map(\.sessions) == ["90 sessions", "25 sessions", "21 sessions"])
        #expect(model.worthCount == "3 skills" && model.worthLine == nil)
        let mock = Self.idle()
        #expect(mock.worth.map(\.name) == ["review-pr"] && mock.worth.count == SkillsRankedModelTests.ranked().counts.worthAdding)
    }

    @Test("a never-ran row says when it was added, from the core's first-seen time")
    func addedNote() {
        let model = Self.idle()
        let note = { (name: String) in model.neverRan.first { $0.name == name }?.added }
        #expect(note("pdf-extract") == "added 41 days ago" && note("changelog-writer") == "added 63 days ago")
        #expect(note("release-notes") == "added 2 hours ago")
        // No first-seen time: nothing is said.
        var rows = D.loadout(.skill, specs: [Spec(name: "bare", description: "d", claude: 0, codex: 0, addedDays: 5)], registry: D.registry(count: 2),
                             now: Self.now)
        for index in rows.items.indices { rows.items[index].firstSeen = nil }
        let ranked = SkillsRankedModelTests.ranked(specs: [Spec(name: "bare", description: "d", claude: 0, codex: 0)], loadout: .some(rows))
        #expect(SkillsIdleModel.make(ranked, kept: [], now: Self.now).neverRan[0].added == nil)
    }

    // MARK: Marks and buttons

    @Test("a never-ran row gets Keep and Remove when ready, a clock when too new, a lock for a plugin or a project, and Kept when kept")
    func decisions() {
        let model = Self.idle()
        let decision = { (name: String) in model.neverRan.first { $0.name == name }!.decision }
        #expect(decision("pdf-extract") == .decide && decision("changelog-writer") == .decide)
        #expect(decision("release-notes") == .tooNew)
        #expect(decision("brand-voice") == .readOnly(.plugin), "a plugin's")
        #expect(decision("checkout-flows") == .readOnly(.project), "a project's")
        let kept = Self.idle(kept: ["skill::pdf-extract"])
        #expect(kept.neverRan.first { $0.name == "pdf-extract" }!.decision == .kept)
        #expect(kept.neverRan.first { $0.name == "changelog-writer" }!.decision == .decide)
        #expect(SkillsIdleModel.Decision.allMarks == [nil, "Too new", "Read-only", "Kept"])
    }

    @Test("each reason a skill is read-only has its own true sentence; the mark says Read-only for all")
    func readOnlyReasons() {
        let model = Self.idle()
        let help = { (name: String) in model.neverRan.first { $0.name == name }!.decision.help }
        #expect(help("brand-voice") == "Owned by a plugin: SpaceVibe does not change it")
        #expect(help("checkout-flows") == "Belongs to a project: SpaceVibe does not change it")
        // Neither a plugin's nor a project's, and none of its folders may be written: it says that, not "a plugin or a project".
        var rows = D.loadout(.skill, specs: [Spec(name: "stuck", description: "d", claude: 0, codex: 0, addedDays: 90)], registry: D.registry(count: 2),
                             now: Self.now)
        for index in rows.items.indices {
            rows.items[index].removable = false
            rows.items[index].project = "~/work/odd"
        }
        let ranked = SkillsRankedModelTests.ranked(specs: [Spec(name: "stuck", description: "d", claude: 0, codex: 0)], loadout: .some(rows))
        let stuck = SkillsIdleModel.make(ranked, kept: [], now: Self.now).neverRan[0]
        #expect(stuck.decision == .readOnly(.noFolder) && stuck.decision.mark == "Read-only")
        #expect(stuck.decision.help == "None of its folders is one SpaceVibe may change")
        for why in [SkillsIdleModel.Decision.Why.plugin, .project, .noFolder] {
            #expect(SkillsIdleModel.Decision.readOnly(why).mark == "Read-only")
        }
        let helps = [SkillsIdleModel.Decision.Why.plugin, .project, .noFolder].compactMap { SkillsIdleModel.Decision.readOnly($0).help }
        #expect(Set(helps).count == 3 && !helps.contains { $0.contains("plugin or a project") })
    }

    @Test("a row has the buttons exactly when the page calls it ready to decide")
    func buttonsMatchReadyToDecide() {
        let ranked = SkillsRankedModelTests.ranked(kept: ["skill::changelog-writer"])
        let model = SkillsIdleModel.make(ranked, kept: ["skill::changelog-writer"], now: Self.now)
        for entry in model.neverRan {
            #expect((entry.decision == .decide) == entry.row.isReadyToDecide, "\(entry.name)")
            #expect((entry.decision.mark == nil) == (entry.decision == .decide))
        }
        // The tile and the buttons agree.
        #expect(model.neverRan.filter { $0.decision == .decide }.count == ranked.counts.readyToDecide)
    }

    // MARK: Add to

    private static func claudeOnly(_ name: String = "wanted") -> Spec { Spec(name: name, description: "d", claude: 30) }

    @Test("one agent that cannot read it: the button names it and adds at once, with no menu")
    func addToOne() {
        let worth = Self.idle(specs: [Self.claudeOnly()], clis: 2).worth[0]
        #expect(worth.targets.map(\.id) == ["codex"] && worth.buttonTitle == "Add to Codex" && !worth.hasMenu && worth.menu.isEmpty)
    }

    @Test("two agents: the button reads Add to and the menu lists each agent, then All 2 agents")
    func addToTwo() {
        // Five agents: Cursor CLI and opencode read ~/.claude/skills, so only Codex and Copilot CLI cannot.
        let worth = Self.idle(specs: [Self.claudeOnly()], clis: 5).worth[0]
        #expect(worth.targets.map(\.id) == ["codex", "copilot"] && worth.buttonTitle == "Add to" && worth.hasMenu)
        #expect(worth.menu.map(\.title) == ["Codex", "Copilot CLI", "All 2 agents"] && worth.menu.map(\.id) == ["codex", "copilot", "all"])
        #expect(worth.targets(forPick: "all").map(\.id) == ["codex", "copilot"] && worth.targets(forPick: "copilot").map(\.id) == ["copilot"])
    }

    @Test("three agents: the menu ends in All 3 agents")
    func addToThree() {
        let worth = Self.idle(specs: [Self.claudeOnly()], clis: 7).worth[0]
        #expect(worth.targets.map(\.id) == ["codex", "copilot", "antigravity"])
        #expect(worth.menu.map(\.title) == ["Codex", "Copilot CLI", "Antigravity CLI", "All 3 agents"])
    }

    @Test("an agent that cannot read it but has no folder of its own for it is not offered")
    func notAddable() {
        // Codex's only folder for the skill is the shared one in this row's readers map (no copy target): none is offered.
        let item = Self.idle(specs: [Self.claudeOnly()], clis: 2).worth[0]
        #expect(item.targets.allSatisfy { SkillPanelModel.action(item.row.item, cli: $0.id) == .add })
        // A plugin's skill is never worth adding, so never listed.
        let plugin = Spec(name: "plug", description: "d", claude: 40, plugin: "design-kit")
        #expect(Self.idle(specs: [plugin]).worth.isEmpty)
    }

    // MARK: See all

    @Test("see all counts every skill some agent cannot read, whatever its sessions, and shows when more than the list holds")
    func seeAll() {
        let ranked = SkillsRankedModelTests.ranked()
        let model = SkillsIdleModel.make(ranked, kept: [], now: Self.now)
        let missing = ranked.rows.filter { $0.reach.contains { $0.reach == .missing } }
        #expect(missing.count == ranked.counts.missingSomewhere && ranked.rowsMissingSomewhere.map(\.id) == missing.map(\.id))
        #expect(Set(missing.map(\.name)) == ["changelog-writer", "review-pr", "api-docs", "figma-sync", "db-seed", "checkout-flows", "brand-voice"])
        #expect(model.seeAll == "See all 7 skills that are missing somewhere")
        // A skill missing in one agent but used less than 20 times is counted; it is not worth adding.
        #expect(ranked.rowsMissingSomewhere.contains { $0.name == "api-docs" && !$0.isWorthAdding })
    }

    @Test("see all is absent when the list already holds every missing skill, and says 'the 1 skill' for one")
    func seeAllEdges() {
        #expect(Self.idle(specs: [Self.claudeOnly()]).seeAll == nil)
        #expect(Self.idle(specs: [Spec(name: "both", description: "d", claude: 30, codex: 30)]).seeAll == nil)
        let one = Self.idle(specs: [Spec(name: "small", description: "d", claude: 3)])
        #expect(one.worth.isEmpty && one.seeAll == "See the 1 skill that is missing somewhere")
    }

    @Test("the hidden filter's rows are the missing-somewhere skills in rank order, and the page words are the glossary's")
    func hiddenFilterRows() {
        let ranked = SkillsRankedModelTests.ranked()
        let rows = ranked.rowsMissingSomewhere
        #expect(rows.map(\.id) == ranked.rows.map(\.id).filter { id in rows.contains { $0.id == id } }, "rank order")
        #expect(SkillsRankedWording.missingHeading(count: 7) == "Missing somewhere \u{00B7} 7")
        #expect(SkillsRankedWording.noneMissing(agent: nil) == "No skill is missing somewhere.")
    }

    // MARK: Empty lists

    @Test("an empty list shows one quiet line instead of rows; with both empty the panel shows both lines")
    func emptyLines() {
        let model = Self.idle(specs: [Spec(name: "both", description: "d", claude: 30, codex: 30)])
        #expect(model.neverRan.isEmpty && model.worth.isEmpty)
        #expect(model.neverRanLine == "Nothing to decide." && model.worthLine == "Nothing to add.")
        #expect(model.neverRanCount == "0 skills" && model.worthCount == "0 skills")
        // One list empty, the other not.
        let onlyNever = Self.idle(specs: [Spec(name: "old", description: "d", claude: 0, codex: 0, addedDays: 90)])
        #expect(onlyNever.neverRanLine == nil && onlyNever.worthLine == "Nothing to add.")
        let onlyWorth = Self.idle(specs: [Self.claudeOnly()])
        #expect(onlyWorth.neverRanLine == "Nothing to decide." && onlyWorth.worthLine == nil)
    }

    @Test("while the first usage scan runs the lists are not known: a counting line, never 'Nothing to decide'")
    func counting() {
        let model = Self.idle(scanning: true)
        #expect(model.isCounting && model.neverRanLine == "Counting sessions\u{2026}" && model.worthLine == "Counting sessions\u{2026}")
        #expect(model.neverRanCount.isEmpty && model.worthCount.isEmpty)
    }

    @Test("every word of the panel says agents, never CLIs, and Never used is the page's word (ND35)")
    func words() {
        let model = Self.idle(specs: [Self.claudeOnly()], clis: 5)
        var texts = [SkillsIdleModel.neverRanTitle, SkillsIdleModel.worthTitle, SkillsIdleModel.neverRanEmpty, SkillsIdleModel.worthEmpty,
                     SkillsIdleModel.counting] + SkillsIdleModel.Decision.allMarks.compactMap { $0 }
        texts += model.worth.flatMap { [$0.buttonTitle ?? "", $0.spoken] + $0.menu.map(\.title) }
        texts += Self.idle().neverRan.map(\.spoken)
        #expect(texts.allSatisfy { !$0.contains("CLI") || $0.contains("Copilot CLI") || $0.contains("Cursor CLI") })
        #expect(!texts.joined().localizedCaseInsensitiveContains("never ran") && SkillsIdleModel.neverRanTitle == "Never used")
    }
}

extension SkillsIdleModel.Decision {
    /// Each decision's mark, in the declaration's order.
    static var allMarks: [String?] { [SkillsIdleModel.Decision.decide, .tooNew, .readOnly(.noFolder), .kept].map(\.mark) }
}

/// The log window in the Skills list header and the panel (RS-T10): where it comes from, what it says and what shows without it.
@Suite("Skills log window")
@MainActor
struct SkillsLogWindowTests {
    static let now = EquipListModelTests.now // 2027-01-15 in UTC

    private static func window(_ oldest: String?) -> CoreLogWindow { CoreLogWindow(files: 1, oldest: oldest, newest: nil) }

    @Test("the days are whole UTC days from the oldest log's day; with two windows the longest is used")
    func days() {
        let both = CoreUsageWindows(claude: Self.window("2026-12-22"), codex: Self.window("2027-01-06"))
        #expect(SkillsLogWindow.days(both, now: Self.now) == 24)
        #expect(SkillsLogWindow.days(CoreUsageWindows(claude: Self.window(nil), codex: Self.window("2027-01-06")), now: Self.now) == 9, "an agent with no dated log is left out")
        #expect(SkillsLogWindow.days(CoreUsageWindows(claude: Self.window("2027-01-15"), codex: Self.window(nil)), now: Self.now) == 0)
        #expect(SkillsLogWindow.days(CoreUsageWindows(claude: Self.window("2027-02-01"), codex: Self.window(nil)), now: Self.now) == 0, "a clock that moved back reads 0, never negative")
    }

    @Test("with no window known, or no date in it, there is no number")
    func unknown() {
        #expect(SkillsLogWindow.days(nil, now: Self.now) == nil)
        #expect(SkillsLogWindow.days(CoreUsageWindows(claude: Self.window(nil), codex: Self.window(nil)), now: Self.now) == nil)
        #expect(SkillsLogWindow.days(CoreUsageWindows(claude: Self.window("not a day"), codex: Self.window(nil)), now: Self.now) == nil)
    }

    @Test("the header reads Sessions · last N days, and plain Sessions without a window")
    func wording() {
        #expect(SkillsRankedWording.column(windowDays: 24) == "Sessions \u{00B7} last 24 days")
        #expect(SkillsRankedWording.column(windowDays: 1204) == "Sessions \u{00B7} last 1,204 days")
        #expect(SkillsRankedWording.column(windowDays: 1) == "Sessions \u{00B7} last day" && SkillsRankedWording.column(windowDays: 0) == "Sessions \u{00B7} today")
        #expect(SkillsRankedWording.column(windowDays: nil) == "Sessions" && SkillsRankedWording.column == "Sessions")
    }

    @Test("the ranked model carries the days, and none while a scan runs")
    func rankedModel() {
        let windows = CoreUsageWindows(claude: Self.window("2026-12-22"), codex: Self.window("2027-01-06"))
        let list = EquipListModelTests.model(.skills)
        #expect(SkillsRankedModel.make(from: list, kept: [], windows: windows, now: Self.now).windowDays == 24)
        #expect(SkillsRankedModel.make(from: list, kept: [], windows: nil, now: Self.now).windowDays == nil)
        let scanning = EquipListModelTests.model(.skills, scanning: true)
        #expect(SkillsRankedModel.make(from: scanning, kept: [], windows: windows, now: Self.now).windowDays == nil)
    }

    @Test("the panel's Sessions figure takes the same label")
    func panelFigure() {
        let ranked = SkillsRankedModelTests.ranked()
        let row = ranked.rows.first { $0.name == "lint-fixer" }!
        let with = SkillPanelModel.make(row, kept: [], now: Self.now, windowDays: 24)
        let without = SkillPanelModel.make(row, kept: [], now: Self.now)
        #expect(with.figures.first?.label == "Sessions \u{00B7} last 24 days" && without.figures.first?.label == "Sessions")
        #expect(with.figures.first?.value == without.figures.first?.value, "the figure itself does not change")
    }

    @Test("the store keeps the window a usage scan returns, and the page reads it")
    func storeKeepsTheWindow() async {
        let today = EquipShotData.usageDay(Date())
        let old = EquipShotData.usageDay(Date().addingTimeInterval(-24 * 86_400))
        let windows = CoreUsageWindows(claude: Self.window(old), codex: Self.window(today))
        let core = PanelFakeCore(windows: windows)
        let model = FrameModel(core: core, toasts: ToastCenter(announce: false), route: FrameRoute(page: .skills))
        #expect(model.store.snapshot.usageWindows == nil, "nothing before a scan answers")
        await model.store.start()
        model.store.stop()
        #expect(model.store.snapshot.usageWindows == windows)
        let ranked = EquipPageState.of(model, kind: .skills).ranked()
        #expect(ranked.windowDays == 24 && SkillsRankedWording.column(windowDays: ranked.windowDays) == "Sessions \u{00B7} last 24 days")
    }

    @Test("a scan that reports no dated log leaves the header plain")
    func storeWithoutDates() async {
        let model = FrameModel(core: PanelFakeCore(), toasts: ToastCenter(announce: false), route: FrameRoute(page: .skills))
        await model.store.start()
        model.store.stop()
        #expect(model.store.snapshot.usageWindows != nil)
        #expect(EquipPageState.of(model, kind: .skills).ranked().windowDays == nil)
    }
}
