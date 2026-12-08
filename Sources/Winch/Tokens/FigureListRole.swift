import SwiftUI

// The dark mock's figures, filters, agent tiles and lists (PT-R2, layer 2 part B): the sizes `base.css` gives the hero and stat
// tiles (`.tile.hero`, `.tile.stack`), the pills, the agent logo tile (`.ag`), the ranked list row (`ol.all > li`), the group
// head (`li.grp`), the pace meter (`.mt`) and the table row (`.tr`) that the scales in `LayoutRole` do not name. Components
// read these, never a literal (RB-F3).
enum FigureListRole {
    // Tiles (`.tiles.hero-row`, mock D47: label line 20, gap 4, figure line 24, gap 4, sub-line 16 = 68)
    /// The label line of the hero and the stat tiles.
    static let tileLabelLine: CGFloat = 20
    /// The figure line of a stat tile, and the hero's unit line, so both tile kinds share baselines.
    static let tileFigureLine: CGFloat = 24
    /// The sub-line of both tile kinds.
    static let tileSubLine: CGFloat = 16
    /// Between the hero figure and its text column (`.tile.hero{gap:20px}`), 16 below 700 high.
    static let heroGap = SpaceRole.step20
    static let heroGapCompact = SpaceRole.step16
    /// The hero's pending block while a scan runs (`sk(64, 50, 12)`, mock S83), and a stat figure's (`sk(32, 15)`).
    static let heroPendingWidth: CGFloat = 64
    static let heroPendingHeight: CGFloat = 50
    static let heroPendingCorner: CGFloat = 12
    static let statPendingWidth: CGFloat = 32
    static let statPendingHeight: CGFloat = 15
    static let statPendingCorner: CGFloat = 5
    /// Small tiles in the hero row below this share of the spanning form: hero 2fr, three tiles 1fr (mock S95).
    static let heroSpanningShare: CGFloat = 2

    // Agent logo tile (`.ag`): 20 x 20, radius 6, a 13 pt one-colour mark.
    static let agentMark: CGFloat = 13
    /// The worth-adding tile's dashed ring (`1px dashed #8672F0`): a dash and its gap.
    static let worthDash: [CGFloat] = [3, 2]

    // Ranked list row (`ol.all > li`, grid `[18px] 26px 1fr auto 84px 30px`, 12 apart)
    static let checkboxColumn: CGFloat = 18
    static let rankColumn: CGFloat = 26
    static let meterColumn: CGFloat = 84
    static let numberColumn: CGFloat = 30
    /// The marker after a name (lock, clock: `.mk`, 13 pt).
    static let markerIcon: CGFloat = 13
    /// The row's usage meter (`.r-bar`, 6 high).
    static let rowMeter: CGFloat = 6
    /// The row checkbox's 1.5 border (`.cb`).
    static let checkboxEdge: CGFloat = 1.5
    /// The bottom fade of a list that scrolls inside its card in a compact window (mock S98).
    static let listFade: CGFloat = 28
    /// A list group head (`li.grp`): 36, 32 when it is the first.
    static let groupHeadHeight = SizeRole.navItemHeight
    static let groupHeadFirstHeight = SizeRole.pillHeight

    // Meter with a pace tick (`.mt`): 6 high, the tick 2 wide and 4 past the track above and below, haloed 2 in the row's
    // fill; the panel's big form 8 high with a 3 wide tick 5 past.
    static let paceMeter: CGFloat = 6
    static let paceTickWidth: CGFloat = 2
    static let paceTickOverhang: CGFloat = 4
    static let paceMeterBig: CGFloat = 8
    static let paceTickWidthBig: CGFloat = 3
    static let paceTickOverhangBig: CGFloat = 5
    static let paceTickHalo: CGFloat = 2
    /// At or under this share left a window reads red whatever its pace (mock `.mt.red`: "over or at 5% or less").
    static let paceLowShare = 0.05
    /// The meter's key in a card head (`.mt-key`): a 14 x 6 fill swatch, then 8 on a 2 x 11 tick swatch, each 6 from its word.
    static let paceKeyFillWidth: CGFloat = 14
    static let paceKeyTickHeight: CGFloat = 11
    static let paceKeyGap = SpaceRole.step6
    static let paceKeyTickLead = SpaceRole.step8
    /// The big meter in the panel (`.mt.big`): 8 above it, 12 under it.
    static let paceBigTop = SpaceRole.step8
    static let paceBigBottom = SpaceRole.step12

    // A Window row (`.lm .all li.w`, mock L2): 56 high, glyph 16 | name, word and meter | 116 for the share and the reset,
    // 12 between the columns and 8 between the two lines.
    static let windowGlyphColumn = SizeRole.icon16
    static let windowTrailingColumn: CGFloat = 116
    static let windowLineGap = SpaceRole.step8
    static let windowCountdownGap = SpaceRole.step6
    /// The one Unmeasurable line at the list's foot (`li.grp.un`, RD-R10): 56 high, 8 above it.
    static let unmeasurableTop = SpaceRole.step8
    static let unmeasurableTextGap = SpaceRole.step2
    /// A note under a group head wraps by this width, inside the compact list's 520 column too.
    static let groupNoteMaxWidth: CGFloat = 440

    // Inbox (`src/pages/inbox.mjs`): job tiles that filter, finding rows, the kept foot.
    /// An on job tile's edge: the 1 pt border plus the 1 pt inset ring (`.ib-f.on`).
    static let activeTileEdge: CGFloat = 2
    /// The `list-filter` glyph at the right of a job tile's label (13 pt).
    static let tileFilterGlyph: CGFloat = 13
    /// The severity glyph that leads a group head (`.g-sev .ic`, 17 pt).
    static let severityGlyph: CGFloat = 17
    /// The finding row's fact column (`.ib-fact`, grid `26px 1fr auto 96px`).
    static let findingFactColumn: CGFloat = 96
    /// The kind tile of a finding row and an Inbox panel title (`.kind-tile`, 24 x 24, radius 8, a 14 pt glyph).
    static let kindTileGlyph = SizeRole.icon14
    /// The kept foot sits 6 under the rows (`.ib-foot{margin-top:6px}`), its toggle row 40 high.
    static let keptFootTop = SpaceRole.step6

    // Clean (`src/pages/clean.mjs`): a sized row (grid `[18px] 26px 1fr auto 64px 80px`), the panel's log buckets.
    /// The size meter or "In use" column of a sized row.
    static let sizeMeterColumn: CGFloat = 64
    /// The size column, right-aligned.
    static let sizeColumn: CGFloat = 80
    /// A size skeleton (`sk(48, 11)`) and a group total's (`sk(44, 12)`).
    static let sizePendingWidth: CGFloat = 48
    static let totalPendingWidth: CGFloat = 44
    /// A log bucket row of the panel (`.cl-bk`): the age 90, the meter 90 and the size 52 wide.
    static let bucketAgeColumn: CGFloat = 90
    static let bucketMeterWidth: CGFloat = 90
    static let bucketSizeColumn: CGFloat = 52

    // Activity (`src/pages/activity.mjs`): the two-line session and failure row (`.ac .all li.s`, grid `16px 1fr auto`, 12
    // apart, 4 between the lines) and the idle state's quiet dot (4 pt, `ink3` at 70 %).
    static let twoLineGlyphColumn = SizeRole.icon16
    static let twoLineGap = SpaceRole.step4
    static let idleDot: CGFloat = 4
    static let idleDotOpacity = 0.7

    // Hooks (`src/pages/hooks.mjs`): a Hook row (`.hk .all li`, grid `20px 1fr 84px 44px`): the runs right-aligned in 84,
    // the errors in 44.
    static let hookRunsColumn: CGFloat = 84
    static let hookErrorsColumn: CGFloat = 44
}

extension OpacityRole {
    /// A missing agent's mark (`.ag svg{opacity:.75}`, mock D14 O5).
    static let missingAgentMark = 0.75
    /// A worth-adding agent's mark (`.worth .ag:not(.on) svg{opacity:.9}`).
    static let worthAgentMark = 0.9
}
