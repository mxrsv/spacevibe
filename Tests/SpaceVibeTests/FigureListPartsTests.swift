import Foundation
import Testing
@testable import SpaceVibe

/// The logic of the dark mock's figures, filters, agent tiles and lists (PT-R2, part B): medals, usage shares, the idle and
/// unknown display, pace tones, hairlines, the hero row's widths and the pill label.
@Suite("Dark mock parts: figures, filters, agents and lists")
struct FigureListPartsTests {
    @Test("ranks 1 to 3 are medals, 4 and up plain, none or zero unranked")
    func medals() {
        #expect(RankTile.Medal.forRank(1) == .gold)
        #expect(RankTile.Medal.forRank(2) == .silver)
        #expect(RankTile.Medal.forRank(3) == .bronze)
        #expect(RankTile.Medal.forRank(4) == .plain)
        #expect(RankTile.Medal.forRank(40) == .plain)
        #expect(RankTile.Medal.forRank(nil) == .unranked)
        #expect(RankTile.Medal.forRank(0) == .unranked)
        #expect(RankTile.Medal.forRank(3).isMedal && !RankTile.Medal.forRank(4).isMedal)
    }

    @Test("a used item shows its count and a share; idle shows 0 and unknown a dash, both without a bar")
    func usage() {
        let used = UsageShare(count: 43)
        #expect(!used.isIdle)
        #expect(used.figure == "43")
        #expect(abs((used.share(of: 67) ?? -1) - 43.0 / 67.0) < 1e-9)
        #expect(UsageShare(count: 67).share(of: 67) == 1)
        #expect(UsageShare(count: 90).share(of: 67) == 1)
        #expect(UsageShare(count: 5).share(of: 0) == nil)

        let idle = UsageShare(count: 0)
        #expect(idle.isIdle && idle.figure == "0" && idle.share(of: 67) == nil)
        let unknown = UsageShare(count: nil)
        #expect(unknown.isIdle && unknown.figure == "–" && unknown.share(of: 67) == nil)
        #expect(UsageShare.clamped(.nan) == 0)
        #expect(UsageShare.clamped(-1) == 0)
    }

    @Test("pace: stale is never judged, 5 % or less is over, less left than time left is behind")
    func pace() {
        #expect(PaceTone.judge(leftShare: 0.77, timeLeftShare: 0.88) == .behind)
        #expect(PaceTone.judge(leftShare: 0.64, timeLeftShare: 0.43) == .onPace)
        #expect(PaceTone.judge(leftShare: 0.5, timeLeftShare: 0.5) == .onPace)
        #expect(PaceTone.judge(leftShare: 0.05, timeLeftShare: 0.01) == .over)
        #expect(PaceTone.judge(leftShare: 0, timeLeftShare: 0.9) == .over)
        #expect(PaceTone.judge(leftShare: 0.01, timeLeftShare: 0.9, isStale: true) == .stale)
    }

    @Test("a hairline sits above every row but the first, a lit row and the row under a lit one")
    func hairlines() {
        #expect(RowHairline.above(isFirst: false, isLit: false, previousIsLit: false))
        #expect(!RowHairline.above(isFirst: true, isLit: false, previousIsLit: false))
        #expect(!RowHairline.above(isFirst: false, isLit: true, previousIsLit: false))
        #expect(!RowHairline.above(isFirst: false, isLit: false, previousIsLit: true))
        #expect(ListRowSelection.ticked.isLit && ListRowSelection.selected.isLit && !ListRowSelection.none.isLit)
    }

    @Test("the hero row: hero as wide as the list column and three equal tiles, or hero 2fr and tiles 1fr")
    func heroRow() {
        // 1440 window: 240 sidebar, 32 padding each side, so 1136 of content.
        let regular = HeroRowWidths.columns(total: 1136, heroWidth: FrameRole.listColumnWidth)
        #expect(regular[0] == 584)
        #expect(regular[1] == regular[2] && regular[2] == regular[3])
        #expect(abs(regular.reduce(0, +) + 3 * FrameRole.splitGap - 1136) < 1e-9)

        let spanning = HeroRowWidths.columns(total: 1000, heroWidth: nil)
        #expect(abs(spanning[0] - 2 * spanning[1]) < 1e-9)
        #expect(abs(spanning.reduce(0, +) + 3 * FrameRole.splitGap - 1000) < 1e-9)

        #expect(HeroRowForm.at(windowWidth: 1440) == .listColumn(584))
        #expect(HeroRowForm.at(windowWidth: 1200) == .listColumn(520))
        #expect(HeroRowForm.at(windowWidth: 1000) == .spanning)
        #expect(HeroRowWidths.columns(total: 100, heroWidth: 584).allSatisfy { $0 >= 0 })
    }

    @Test("a pill reads 'Name · count'; an agent with no mark shows its first letter")
    func labels() {
        #expect(FilterPill.label("In use", count: 9) == "In use · 9")
        #expect(FilterPill.label("All agents", count: nil) == "All agents")
        #expect(AgentTileGlyph.letter(of: "droid") == .letter("D"))
        #expect(AgentTileGlyph.letter(of: "") == .letter("?"))
    }
}
