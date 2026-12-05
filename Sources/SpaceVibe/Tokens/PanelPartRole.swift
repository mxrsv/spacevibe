import SwiftUI

// The dark mock's right panel, pending and failure parts and overlays (PT-R2, part C): the numbers `base.css`,
// `pages/states.mjs` and `overlay-parts.mjs` of the mock set give these parts that `SpaceRole`, `RadiusRole` and `SizeRole`
// do not name. Every spacing is on the D47 scale; the few values off it (a column width, a track, a text measure) are
// geometry the mock draws, named here so no component holds a number.

/// The right panel (`panel()`, `.rail.one`; system.md section 3 "Right panel").
enum PanelRole {
    /// The card's side inset, shared with every card (mock D47).
    static let sideInset = FrameRole.cardSideInset
    /// A section's padding above and below (`.sec`), and the first section's top (`.sec:first-child`).
    static let sectionPadding = SpaceRole.step12
    static let firstSectionTop = SpaceRole.step16
    /// The title row's gap, and the sub-line under it (`.rail-title`, `.rail-sub`).
    static let titleGap = SpaceRole.step8
    static let subLineGap = SpaceRole.step4
    /// The kind tile and the close control: 24, radius 8; the close pulls 6 into the card's inset (`.rail-x` margin).
    static let kindTileSide = SizeRole.badgeHeight
    static let closeSide = SizeRole.badgeHeight
    static let closePull = SpaceRole.step6
    /// Prose keeps to about 62 characters of 13 pt Inter (`.prose` `max-width: 62ch`).
    static let proseMaxWidth: CGFloat = 490
    /// A Settings row's quiet line keeps to about 44 characters of 12 pt Inter (`.se .sx span` `max-width: 44ch`).
    static let settingDetailMaxWidth: CGFloat = 340
    /// The stats row (`.stats`): 2 above, 16 below, label to figure 4, figure to unit 6, 20 after each divider.
    static let statsTop = SpaceRole.step2
    static let statsBottom = SpaceRole.step16
    static let statLabelGap = SpaceRole.step4
    static let statUnitGap = SpaceRole.step6
    static let statDividerPadding = SpaceRole.step20
    /// The agent block (`.a-head`, `.agents li`): head 6 above the rows, 40 pt rows 8 apart, a 104 name column and a 132
    /// usage column (6 pt meter, 8 to the number, the number 22 wide).
    static let agentHeadBottom = SpaceRole.step6
    static let agentRowHeight = SizeRole.listRow
    static let agentRowGap = SpaceRole.step8
    static let agentNameColumn: CGFloat = 104
    static let agentUseColumn: CGFloat = 132
    static let agentMeterHeight = SizeRole.meterHero
    static let agentUseGap = SpaceRole.step8
    static let agentCountWidth: CGFloat = 22
    /// A list's head (`.card-head`): 8 above the rows, 12 between title and count.
    static let listHeadBottom = SpaceRole.step8
    static let listHeadGap = SpaceRole.step12
    /// A task row (`.acts li`): 8 above and below, 12 to its buttons, name to sub-line 2, buttons 6 apart.
    static let taskRowPadding = SpaceRole.step8
    static let taskRowGap = SpaceRole.step12
    static let taskTextGap = SpaceRole.step2
    static let taskTrailingGap = SpaceRole.step6
    /// The "See all" row (`.links.seeall`): 2 under the last task, its hairline, then 12 to the text.
    static let seeAllOffset = SpaceRole.step2
    static let seeAllTop = SpaceRole.step12
    /// The note (`.note`): 12 above and below, 16 beside, icon 8 from the text and 2 down.
    static let notePaddingVertical = SpaceRole.step12
    static let notePaddingHorizontal = SpaceRole.step16
    static let noteGap = SpaceRole.step8
    static let noteIconDrop = SpaceRole.step2
    /// A fact row (`.lm-kv li`): 40 high, the label in a 112 column, 8 to the value.
    static let factRowHeight = SizeRole.listRow
    static let factLabelColumn: CGFloat = 112
    static let factGap = SpaceRole.step8
    /// The verdict under the big meter (`.lm-verdict`): the badge 8 before its sentence.
    static let verdictGap = SpaceRole.step8
    /// The action group (`.sec.actions`): buttons 6 apart.
    static let actionGap = SpaceRole.step6

    /// The panel as a sheet from the right below `FrameRole.sheetBelowWidth`: `min(460px, 100%)` of the split.
    static func sheetWidth(available: CGFloat) -> CGFloat { max(0, min(FrameRole.panelSheetWidth, available)) }
}

/// The pending parts and the failed and stale states (`.sk`, `.card-foot.rd`, `.pending-read`, `.sf-card`, `.stale`).
enum PendingRole {
    /// The reading foot: 12 under the hairline, a 120 × 3 track whose fill is 40 % of it, 12 to the text.
    static let footTop = SpaceRole.step12
    static let readingTrackWidth: CGFloat = 120
    static let readingTrackHeight = SizeRole.meterProgress
    static let readingTrackFillShare: CGFloat = 0.4
    static let readingGap = SpaceRole.step12
    /// The pending dot that stands in for a sidebar count while a read runs: 5 pt, `ink3` at 70 %.
    static let pendingDot: CGFloat = 5
    static let pendingDotOpacity = 0.7
    /// The failed card (`.sf-card`): padding 24 24 32; a 36 pt red-tinted tile with an 18 pt glyph; title 20 below it, the
    /// sentence 8 below (at most about 48 characters of 14 pt), the action 20 below.
    static let failedPadding = SpaceRole.step24
    static let failedBottomPadding = SpaceRole.step32
    static let failedTileSide: CGFloat = 36
    static let failedGlyphSide: CGFloat = 18
    static let failedTitleTop = SpaceRole.step20
    static let failedTextTop = SpaceRole.step8
    static let failedTextMaxWidth: CGFloat = 410
    static let failedActionTop = SpaceRole.step20
    /// The stale banner (`.stale`): padding 6 6 6 12, parts 8 apart, 12 above the list head.
    static let staleInset = SpaceRole.step6
    static let staleLeading = SpaceRole.step12
    static let staleGap = SpaceRole.step8
    static let staleBottom = SpaceRole.step12
    /// The skeleton rows of a list while a scan counts (`states.mjs` `skRow`, mock S73): a 24 × 22 rank block, a name block
    /// 11 high whose width cycles through `skeletonNameWidths`, 20 pt agent blocks, an 18 × 11 number block; corners 6 and 4 (the mock's 5 is off the D47 radius scale).
    static let skeletonRankWidth = SizeRole.badgeHeight
    static let skeletonRankHeight: CGFloat = 22
    static let skeletonLineHeight: CGFloat = 11
    static let skeletonLineCorner = RadiusRole.step4
    static let skeletonNumberWidth: CGFloat = 18
    static let skeletonNameWidths: [CGFloat] = [150, 118, 132, 96, 140, 110, 126, 88, 120]
    /// The pending task rows of a panel list (`pendingTask`): a 12 high name block over a 150 × 10 sub-line block.
    static let skeletonTaskNameHeight: CGFloat = 12
    static let skeletonTaskSubHeight: CGFloat = 10
    static let skeletonTaskSubWidth: CGFloat = 150
    static let skeletonTaskNameWidths: [CGFloat] = [128, 104, 142, 116, 98, 134]
    /// The Window rows while Limits measures (`limits.mjs` `skRow`): a name block whose width cycles, a 26 wide share block,
    /// a 54 × 10 reset block; the group head's 120 × 10 note block.
    static let skeletonWindowNameWidths: [CGFloat] = [52, 64, 58, 46]
    static let skeletonShareWidth: CGFloat = 26
    static let skeletonResetWidth: CGFloat = 54
    static let skeletonSmallHeight: CGFloat = 10
    static let skeletonHeadNoteWidth: CGFloat = 120
    /// The pending panel (`mPanel`): a 26 tile and a 150 × 15 title, a 190 × 11 sub-line, 46 / 70 × 17 figures, a 300 × 11
    /// sentence 12 under the meter.
    static let skeletonTileSide: CGFloat = 26
    static let skeletonTitleWidth: CGFloat = 150
    static let skeletonTitleHeight: CGFloat = 15
    static let skeletonSubWidth: CGFloat = 190
    static let skeletonFigureWidths: [CGFloat] = [46, 46, 70]
    static let skeletonFigureHeight: CGFloat = 17
    static let skeletonProseWidth: CGFloat = 300
    static let skeletonProseTop = SpaceRole.step12
    /// The two-line rows while Activity reads (`activity.mjs` `skRow`): a 16 pt glyph block, a title block whose width cycles,
    /// a 40 × 10 age block, a sub-line block whose width cycles, a 52 × 10 state block; the group head's 110 × 10 note.
    static let skeletonTwoLineTitleWidths: [CGFloat] = [140, 116, 128, 120, 132]
    static let skeletonTwoLineSubWidths: [CGFloat] = [190, 170, 150, 160, 160]
    static let skeletonAgeWidth: CGFloat = 40
    static let skeletonWordWidth: CGFloat = 52
}

/// The overlays (`overlay-parts.mjs`): the toast, the confirmation and the menus.
enum OverlayRole {
    /// The overlay shadow (`0 12px 32px rgba(0,0,0,.45)`): SwiftUI's radius is half the CSS blur.
    static let shadowRadius: CGFloat = 16
    static let shadowY: CGFloat = 12
    /// The toast (`.ov-toast`): at least 56 high, padding 8 8 8 16 (12 above and below when it holds more lines), parts 12
    /// apart, its text at most 440 wide and the toast at most as wide as the list column.
    static let toastMinHeight: CGFloat = 56
    static let toastPadding = SpaceRole.step8
    static let toastLeading = SpaceRole.step16
    static let toastTallPadding = SpaceRole.step12
    static let toastGap = SpaceRole.step12
    static let toastTextMaxWidth: CGFloat = 440
    static let toastMaxWidth = FrameRole.listColumnWidth
    static let toastLineGap = SpaceRole.step2
    static let toastGlyphDrop = SpaceRole.step2
    static let toastHintGap = SpaceRole.step8
    static let toastHintLead = SpaceRole.step4
    static let toastSeparatorHeight = SizeRole.badgeHeight
    static let toastSeparatorMargin = SpaceRole.step2
    static let toastDismissSide = SizeRole.smallButtonHeight
    /// The confirmation (`.ov-dialog`): 440 wide, padding 24; the target block 16 below the title (padding 12 16, parts 12
    /// apart, lines 2 apart), the consequence 16 below, the note 8 below, the buttons 24 below and 8 apart.
    static let dialogWidth: CGFloat = 440
    static let dialogPadding = SpaceRole.step24
    static let dialogBlockTop = SpaceRole.step16
    static let targetPaddingVertical = SpaceRole.step12
    static let targetPaddingHorizontal = SpaceRole.step16
    static let targetGap = SpaceRole.step12
    static let targetLineGap = SpaceRole.step2
    static let dialogNoteTop = SpaceRole.step8
    static let dialogButtonsTop = SpaceRole.step24
    static let dialogButtonGap = SpaceRole.step8
    /// The menu card (`.ov-menu`): at least 248 wide (a context menu 232), padding 6; rows 32 high, 8 beside, parts 12 apart;
    /// a separator 6 above and below that runs to the card's edge; a caption row 24 high.
    static let menuMinWidth: CGFloat = 248
    static let contextMenuMinWidth: CGFloat = 232
    static let menuPadding = SpaceRole.step6
    static let menuRowHeight = SizeRole.smallButtonHeight
    static let menuRowInset = SpaceRole.step8
    static let menuRowGap = SpaceRole.step12
    static let menuSeparatorMargin = SpaceRole.step6
    static let menuCaptionHeight = SizeRole.badgeHeight
}

extension ColorRoleValues {
    /// The overlay shadow of a toast, a confirmation, a menu and the panel sheet (`rgba(0,0,0,.45)`).
    static let menuCardShadow = ColorRoleValue(dark: .init(hex: 0x000000, alpha: 0.45), light: .init(hex: 0x000000, alpha: 0.45))
}

extension ColorRole {
    static let menuCardShadow = ColorRoleValues.menuCardShadow.color
}
