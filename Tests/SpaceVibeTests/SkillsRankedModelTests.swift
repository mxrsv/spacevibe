import Foundation
import Testing
@testable import SpaceVibe

/// The Skills page's ranked derivation (RS-T4, RS-T5; SP-R2, SP-R4 to SP-R8): the four counts of the tiles and pills, the order
/// and the ranks, the worth-adding rule, the pill filters, the logo strip's reach, and the blocks' own rules (rank tile, pill,
/// sessions cell). Built from the same synthetic skills the Equip tests use (`EquipShotData`).
@Suite("Skills ranked model")
struct SkillsRankedModelTests {
    typealias D = EquipShotData
    typealias Spec = EquipShotData.Spec

    static func ranked(specs: [Spec]? = nil, clis: Int = 2, kept: Set<String> = [], scanning: Bool = false,
                       loadout: CoreLoadoutRows?? = nil) -> SkillsRankedModel {
        let list = EquipListModelTests.model(.skills, specs: specs, clis: clis, scanning: scanning, kept: kept, loadout: loadout)
        return SkillsRankedModel.make(from: list, kept: kept)
    }

    /// A user skill only Claude Code has, with `sessions` sessions there.
    static func claudeOnly(_ name: String, _ sessions: Int) -> Spec { Spec(name: name, description: "d", claude: sessions) }

    // MARK: Counts

    @Test("the four counts over the mock's skills: installed, in use, never ran, worth adding, and who is in neither")
    func counts() {
        let model = Self.ranked()
        let c = model.counts
        #expect(c.installed == D.skills.count && c.agents == 2)
        // Never ran: pdf-extract, changelog-writer, release-notes, checkout-flows (project), brand-voice (plugin).
        #expect(c.neverRan == 5)
        #expect(c.inUse == D.skills.count - 5 && c.notKnown == 0)
        #expect(c.inUse + c.neverRan + c.notKnown == c.installed)
        // Ready to decide: pdf-extract and changelog-writer only (release-notes is 2 hours old, one is a plugin's, one a project's).
        #expect(Set(model.rows.filter(\.isReadyToDecide).map(\.name)) == ["pdf-extract", "changelog-writer"] && c.readyToDecide == 2)
        // Worth adding: 20+ sessions and Codex lacks it: review-pr (24, Claude only). lint-fixer, commit-helper, test-scaffold have both.
        #expect(Set(model.rows.filter(\.isWorthAdding).map(\.name)) == ["review-pr"] && c.worthAdding == 1)
        #expect(SkillsPill.allCases.map(c.count) == [c.installed, c.inUse, c.neverRan, c.worthAdding])
    }

    @Test("a kept skill is not ready to decide, though it still never ran")
    func keptIsNotReady() {
        let model = Self.ranked(kept: ["skill::pdf-extract"])
        #expect(model.counts.neverRan == 5 && model.counts.readyToDecide == 1)
        #expect(!model.rows.first { $0.name == "pdf-extract" }!.isReadyToDecide)
    }

    @Test("a skill whose usage cannot be known is in neither In use nor Never ran, and shows a dash, never 0")
    func unknownIsInNeither() {
        let model = Self.ranked(specs: [Self.claudeOnly("a", 3), Self.ghost], loadout: .some(Self.unreadable(Self.claudeOnly("a", 3), Self.ghost)))
        let ghost = model.rows.first { $0.name == "ghost" }!
        #expect(ghost.sessions == .unknown && !ghost.isInUse && !ghost.isNeverRan && ghost.rank == nil)
        #expect(model.counts.notKnown == 1 && model.counts.neverRan == 0 && model.counts.inUse == 1)
        #expect(SkillsRankedPage.sessions(ghost, top: model.top) == .unknown)
        #expect(RankedSessionsCell.unknownText == "\u{2013}" && RankedSessionsCell.spoken(.unknown) == "Usage unknown")
    }

    /// Nothing counted in Claude Code and Codex.
    static let ghost = Spec(name: "ghost", description: "d", claude: 0, codex: 0)

    /// Codex's folder could not be read: a skill with no counted use is judged unknown (the mock's `itemStatus`).
    static func unreadable(_ specs: Spec...) -> CoreLoadoutRows {
        D.loadout(.skill, specs: specs, registry: D.registry(count: 2), now: EquipListModelTests.now, unreadable: ["codex"])
    }

    @Test("while the first usage scan runs, the usage figures are not known: no zero, no count")
    func counting() {
        let model = Self.ranked(scanning: true)
        #expect(model.isCounting && model.rows.allSatisfy { $0.sessions == .pending && $0.rank == nil })
        #expect(model.figure(.all) == D.skills.count && model.figure(.inUse) == nil && model.figure(.neverRan) == nil && model.figure(.worthAdding) == nil)
        #expect(model.tiles.map(\.figure) == [NumberWording.count(D.skills.count), nil, nil, nil])
    }

    // MARK: Order and ranks

    @Test("most sessions first; only skills with a session are ranked, 1, 2, 3 and on; the others follow, never ran before unknown")
    func rankingOrder() {
        let model = Self.ranked()
        let ranked = model.rows.filter { $0.rank != nil }
        #expect(ranked.map { $0.rank! } == Array(1...ranked.count))
        #expect(ranked.map(\.total) == ranked.map(\.total).sorted(by: >))
        #expect(model.rows.prefix(3).map(\.name) == ["lint-fixer", "commit-helper", "test-scaffold"])
        #expect(model.rows.prefix(3).map(\.total) == [67, 43, 36])
        // Ranked rows come first, then every other row, with no rank.
        #expect(model.rows.prefix(ranked.count).allSatisfy { $0.rank != nil } && model.rows.dropFirst(ranked.count).allSatisfy { $0.rank == nil })
        #expect(model.rows.dropFirst(ranked.count).allSatisfy { $0.sessions == .zero })
        #expect(model.top == 67)
    }

    @Test("equal counts keep the core's order, and take consecutive ranks")
    func tiesAreStable() {
        let specs = [Self.claudeOnly("b-first", 10), Self.claudeOnly("a-second", 10), Self.claudeOnly("busiest", 12), Self.claudeOnly("c-third", 10)]
        let model = Self.ranked(specs: specs)
        #expect(model.rows.map(\.name) == ["busiest", "b-first", "a-second", "c-third"])
        #expect(model.rows.map(\.rank) == [1, 2, 3, 4])
        // The same data ranks the same way again.
        #expect(Self.ranked(specs: specs).rows.map(\.name) == model.rows.map(\.name))
    }

    @Test("an unranked row keeps its place after the ranked ones, never ran before unknown")
    func unrankedOrder() {
        let specs = [Spec(name: "ghost", description: "d", claude: 0, codex: 0), Self.claudeOnly("used", 2), Spec(name: "never", description: "d", claude: 0, codex: 0)]
        let readable = Self.ranked(specs: specs)
        #expect(readable.rows.map(\.name) == ["used", "ghost", "never"] && readable.rows.map(\.rank) == [1, nil, nil])
        #expect(readable.rows.dropFirst().allSatisfy { $0.sessions == .zero })
    }

    // MARK: Worth adding

    @Test("worth adding is 20 sessions or more: 19 is not, 20 and 21 are")
    func worthAddingThreshold() {
        let model = Self.ranked(specs: [Self.claudeOnly("s19", 19), Self.claudeOnly("s20", 20), Self.claudeOnly("s21", 21)])
        let worth = { (name: String) in model.rows.first { $0.name == name }!.isWorthAdding }
        #expect(!worth("s19") && worth("s20") && worth("s21"))
        #expect(SkillsRankedModel.worthAddingSessions == 20 && model.counts.worthAdding == 2)
    }

    @Test("a skill every shown agent can read is not worth adding, however much it is used")
    func nothingMissing() {
        let both = Spec(name: "both", description: "d", claude: 30, codex: 30)
        #expect(!Self.ranked(specs: [both]).rows[0].isWorthAdding)
    }

    @Test("a plugin's skill is never worth adding, though an agent lacks it")
    func pluginNeverWorthAdding() {
        let plugin = Spec(name: "plug", description: "d", claude: 40, plugin: "design-kit")
        let model = Self.ranked(specs: [plugin, Self.claudeOnly("mine", 40)])
        let row = { (name: String) in model.rows.first { $0.name == name }! }
        #expect(row("plug").isLocked && !row("plug").isWorthAdding)
        #expect(row("mine").isWorthAdding && model.counts.worthAdding == 1)
    }

    @Test("worth adding counts sessions over the shown agents together, and an unreadable agent is not a missing one")
    func worthAddingUsesTotalAndNeverGuesses() {
        // 12 in Claude and 12 in Codex: 24 in total, but both have it. With Codex unreadable it is not "missing".
        let split = Spec(name: "split", description: "d", claude: 12, codex: 12)
        #expect(!Self.ranked(specs: [split]).rows[0].isWorthAdding)
        let only = Self.claudeOnly("only", 25)
        let model = Self.ranked(specs: [only], loadout: .some(Self.unreadable(only)))
        #expect(model.rows[0].reach.map(\.reach) == [.has, .unreadable] && !model.rows[0].isWorthAdding)
    }

    // MARK: Pills

    @Test("each pill shows its rows, in rank order; All shows every one")
    func pillFilters() {
        let model = Self.ranked()
        #expect(model.rows(.all).map(\.id) == model.rows.map(\.id))
        #expect(model.rows(.inUse).count == model.counts.inUse && model.rows(.inUse).allSatisfy { $0.rank != nil })
        #expect(Set(model.rows(.neverRan).map(\.name)) == ["pdf-extract", "changelog-writer", "release-notes", "checkout-flows", "brand-voice"])
        #expect(model.rows(.worthAdding).map(\.name) == ["review-pr"])
        #expect(SkillsPill.allCases.map(\.title) == ["All", "In use", "Never used", "Worth adding"])
        for pill in SkillsPill.allCases { #expect(model.rows(pill).count == model.counts.count(pill), "\(pill)") }
    }

    @Test("the tiles: the labels, figures, units and lines of SP-R2, and only the last line is coloured")
    func tiles() {
        let model = Self.ranked()
        let tiles = model.tiles
        #expect(tiles.map(\.label) == ["Installed", "In use", "Never used", "Worth adding"])
        #expect(tiles.map(\.figure) == ["16", "11", "5", "1"])
        #expect(tiles.map(\.unit) == ["skills", "of 16", "skills", "skills"])
        #expect(tiles[0].note == "Across 2 agents" && tiles[2].note == "2 ready to decide" && tiles[3].note == "20+ sessions, missing somewhere")
        #expect(tiles[1].note == "5 never used")
        #expect(tiles.map(\.emphasis) == [false, false, false, true])
        // One shown agent (the others hidden in Settings): "agent", not "agents".
        let list = EquipListModelTests.model(.skills)
        #expect(SkillsRankedModel.make(rows: list.all, clis: [list.clis[0]], kept: [], isCounting: false).tiles[0].note == "Across 1 agent")
    }

    @Test("In use says how many are not known when some are")
    func inUseNote() {
        let a = Self.claudeOnly("a", 3)
        let model = Self.ranked(specs: [a, Self.ghost], loadout: .some(Self.unreadable(a, Self.ghost)))
        #expect(model.tiles[1].note == "0 never used \u{00B7} 1 not known")
    }

    // MARK: Reach, glyphs, words

    @Test("the strip: every shown agent in order, lit where it can read the skill, whichever folder it reads it from")
    func reachStrip() {
        // Five agents; the skill is in ~/.claude/skills only, which Claude Code, Cursor CLI and opencode read.
        let model = Self.ranked(specs: [Self.claudeOnly("lint", 5)], clis: 5)
        let row = model.rows[0]
        #expect(row.reach.map(\.cli.id) == ["claude", "codex", "cursor", "copilot", "opencode"])
        #expect(row.reach.map(\.reach) == [.has, .missing, .has, .missing, .has])
        #expect(row.reach.map(\.help) == ["Claude Code: has it", "Codex: missing", "Cursor CLI: has it", "Copilot CLI: missing", "opencode: has it"])
        #expect(row.reach.map(\.reach.isLit) == [true, false, true, false, true])
    }

    @Test("the readers map decides over the usage cell; without a map the cell decides")
    func readersOverCells() {
        let spec = Self.claudeOnly("lint", 5)
        var rows = D.loadout(.skill, specs: [spec], registry: D.registry(count: 5), now: EquipListModelTests.now)
        // The cell says Cursor CLI has no copy, but its folder reads ~/.claude/skills: it can read the skill.
        rows.items[0].cliCells?["cursor"] = .missing
        let byMap = Self.ranked(specs: [spec], clis: 5, loadout: .some(rows)).rows[0]
        #expect(byMap.reach.first { $0.cli.id == "cursor" }?.reach == .has)
        // No readers map: the same cell now says missing.
        rows.folders = []
        let byCell = Self.ranked(specs: [spec], clis: 5, loadout: .some(rows)).rows[0]
        #expect(byCell.reach.first { $0.cli.id == "cursor" }?.reach == .missing)
        #expect(byCell.reach.first { $0.cli.id == "claude" }?.reach == .has)
    }

    @Test("an agent without skills reads not supported and is never counted as missing")
    func notSupportedIsNotMissing() {
        let list = EquipListModelTests.model(.skills, specs: [Self.claudeOnly("lint", 30)], clis: 2)
        var clis = list.clis
        clis[1] = CoreRegistryCLI(id: "codex", name: "Codex", supports: CoreRegistrySupports(skill: false, agent: false, hook: false, rule: false, logs: false, limits: false))
        let model = SkillsRankedModel.make(rows: list.all, clis: clis, kept: [], isCounting: false)
        #expect(model.rows[0].reach.map(\.reach) == [.has, .notSupported] && !model.rows[0].isWorthAdding)
        #expect(model.rows[0].reach[1].help == "Codex: not supported")
    }

    @Test("the lock and the clock: a plugin's skill is locked, a new one is marked; the row says so to VoiceOver")
    func glyphs() {
        let model = Self.ranked()
        let row = { (name: String) in model.rows.first { $0.name == name }! }
        #expect(row("brand-voice").isLocked && !row("brand-voice").isRecentlyAdded)
        #expect(row("release-notes").isRecentlyAdded && !row("release-notes").isLocked)
        #expect(!row("lint-fixer").isLocked && !row("lint-fixer").isRecentlyAdded)
        #expect(row("lint-fixer").spoken == "lint-fixer, rank 1, 67 sessions, Claude Code: has it, Codex: has it")
        #expect(row("brand-voice").spoken.hasSuffix("read-only plugin skill") && row("release-notes").spoken.hasSuffix("added recently"))
        #expect(row("pdf-extract").spoken.hasPrefix("pdf-extract, never used"))
    }

    @Test("no label of the page says CLI, and Never used is the page's word (ND35)")
    func words() {
        let model = Self.ranked()
        var texts = model.tiles.flatMap { [$0.label, $0.unit, $0.note] } + SkillsPill.allCases.map(\.title)
        texts += [SkillsRankedWording.heading, SkillsRankedWording.column, SkillsRankedWording.column(windowDays: 24),
                  SkillsRankedWording.missingHeading(count: 3), SkillsRankedWording.noneMissing(agent: "Codex"), SkillsFrame.help, CLIMenuEntries.allAgentsTitle]
        texts += SkillsPill.allCases.map { SkillsRankedWording.noMatch(pill: $0, agent: "Codex") }
        texts += model.rows.flatMap { $0.reach.map(\.help) + [$0.spoken] }
        #expect(texts.allSatisfy { !$0.contains("CLI") || $0.contains("Cursor CLI") || $0.contains("Antigravity CLI") || $0.contains("Copilot CLI") })
        #expect(!texts.joined().localizedCaseInsensitiveContains("never ran") && !texts.joined().contains("Unused"))
        #expect(SkillsPill.neverRan.title == "Never used" && CLIMenuEntries.allAgentsTitle == "All agents")
    }

    // MARK: Blocks

    @Test("the stat tiles stand four across while each has its minimum width, else two rows of two; never fewer than two across")
    func tileGridColumns() {
        let four = 4 * StatTileGrid.minimumTileWidth + 3 * StatTileGrid.gap
        #expect(StatTileGrid.columns(count: 4, width: four) == 4 && StatTileGrid.columns(count: 4, width: 1000) == 4)
        #expect(StatTileGrid.columns(count: 4, width: four - 1) == 2 && StatTileGrid.columns(count: 4, width: 300) == 2)
        #expect(StatTileGrid.columns(count: 2, width: 10) == 2 && StatTileGrid.columns(count: 1, width: 10) == 1 && StatTileGrid.columns(count: 0, width: 10) == 1)
    }

    @Test("the rank tile: gold, silver and bronze for 1 to 3, the raised surface from 4, no tile without a rank")
    func rankTile() {
        #expect([1, 2, 3].allSatisfy(RankTile.isMedal) && ![0, 4, 12].contains(where: RankTile.isMedal))
        #expect(ColorRoleValues.rankGold.dark.hex == 0xE9B949 && ColorRoleValues.rankGoldInk.dark.hex == 0x2A1E02)
        #expect(ColorRoleValues.rankSilver.dark.hex == 0xC5C9D1 && ColorRoleValues.rankSilverInk.dark.hex == 0x1D2027)
        #expect(ColorRoleValues.rankBronze.dark.hex == 0xC58853 && ColorRoleValues.rankBronzeInk.dark.hex == 0x261403)
        #expect(BlockRole.rankTileWidth == 24 && BlockRole.rankTileHeight == 22)
    }

    @Test("the sessions cell: a meter and the count for a used skill, a dimmed 0 for none, a dash for unknown, never 0 for unknown")
    func sessionsCell() {
        let model = Self.ranked()
        let draw = { (name: String) in SkillsRankedPage.sessions(model.rows.first { $0.name == name }!, top: model.top) }
        #expect(draw("lint-fixer") == .count(67, share: 1, bright: true))
        #expect(draw("tidy-imports") == .count(27, share: 27.0 / 67, bright: false))
        #expect(draw("pdf-extract") == .zero)
        #expect(RankedSessionsCell.share(total: 1, top: 1000) == SessionsCell.minimumShare, "a small count still shows a sliver")
        #expect(RankedSessionsCell.spoken(.count(1, share: 1, bright: true)) == "1 session" && RankedSessionsCell.spoken(.zero) == "0 sessions")
    }

    @Test("a filter pill reads \"Name · count\", and \"Name\" alone while the count is pending")
    func pillWording() {
        #expect(FramePill.text(title: "All", count: "14") == "All \u{00B7} 14" && FramePill.text(title: "In use", count: nil) == "In use")
        #expect(FramePill.spoken(title: "Never ran", count: "4") == "Never ran, 4")
    }

    @Test("the logo strip is as wide as its logos, so every row's meter stands in one column")
    func stripWidth() {
        #expect(AgentLogoStrip.width(count: 0) == 0)
        #expect(AgentLogoStrip.width(count: 1) == SizeRole.logo16)
        #expect(AgentLogoStrip.width(count: 2) == 2 * SizeRole.logo16 + BlockRole.agentStripGap)
        #expect(ItemRowHeight.ranked.points == 40)
    }

    @Test("the stat tile reads as one element: label, figure with unit, line")
    func statTileSpoken() {
        #expect(FrameStatTile.spoken(label: "Never ran", figure: "4", unit: "skills", note: "2 ready to decide") == "Never ran, 4 skills, 2 ready to decide")
        #expect(FrameStatTile.spoken(label: "In use", figure: nil, unit: "of 14", note: "Counting sessions") == "In use, counting of 14, Counting sessions")
    }
}
