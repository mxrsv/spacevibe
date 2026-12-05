import SwiftUI

// The window frame's own metrics: the dark mock's skeleton (PT-R3; `system.md` sections 1, 2 and 6 of the mock set, `base.css`
// `--side`, `--pad`, `--list`, `--list-wide`, `.lights` and the compact media queries), and the Settings window's, which
// keeps its own scene until PT-R7.

enum FrameRole {
    /// The Settings window's width (`style.css` `.sw{width:660px}`, style.css:290).
    static let settingsWindowWidth: CGFloat = 660

    /// The Settings window's pane body is at least this tall, so switching panes never resizes the window much
    /// (`.sbody{min-height:380px}`, style.css:302).
    static let settingsBodyMinHeight: CGFloat = 380

    /// One Settings pane tab is at least this wide (`.panes b{min-width:74px}`, style.css:298).
    static let paneTabMinWidth: CGFloat = 74

    /// Where the centre of the window's first traffic light (close) sits, from the window's left and top edges: the mock's
    /// `.side{padding:0 12px}` and `.lights{height:40px;padding:6px 8px 0}` with 12 pt dots centred in what is left, so 12 + 8
    /// + 6 = 26 across and 6 + 34 / 2 = 23 down, in both looks (the sidebar is flush with the window's edges in Glass too).
    /// `FrameWindowButtons` moves the real buttons there and keeps the system's spacing between them.
    static let trafficLightCenter = CGPoint(x: 26, y: 23)
}

// The dark mock's window skeleton (PT-R3; `system.md` sections 1, 2 and 6 of the mock set, `base.css` `--side`, `--pad`,
// `--list`, `--list-wide` and the compact media queries).
extension FrameRole {
    /// The sidebar column (`--side`), and the icon rail it becomes below `compactBelowWidth` (mock S92).
    static let mockSidebarWidth: CGFloat = 240
    static let iconRailWidth: CGFloat = 76
    /// The main column's side padding (`--pad`): 32, 24 below `compactBelowWidth`.
    static let mainSidePadding = SpaceRole.step32
    static let mainSidePaddingCompact = SpaceRole.step24
    /// The main column's bottom padding: 24, 16 below `compactBelowHeight` (mock S97).
    static let mainBottomPadding = SpaceRole.step24
    static let mainBottomPaddingShort = SpaceRole.step16
    /// The page header (title and subtitle, header search and button).
    static let pageHeaderHeight: CGFloat = 72
    /// The header search field; below `compactBelowWidth` it is a 40 pt icon button.
    static let headerSearchWidth: CGFloat = 260
    /// The list column of a split (`--list`): 584, 520 below `compactBelowWidth` (mock S93).
    static let listColumnWidth: CGFloat = 584
    static let listColumnWidthCompact: CGFloat = 520
    /// The Agents page's list (`--list-wide`): 680, 560 below `compactBelowWidth`.
    static let agentsListWidth: CGFloat = 680
    static let agentsListWidthCompact: CGFloat = 560
    /// Between the list and the panel, between hero-row tiles, card to card.
    static let splitGap = SpaceRole.step16
    /// The vertical rhythm: header to hero row, hero row to filters, filters to list.
    static let headerToHeroGap = SpaceRole.step24
    static let heroToFiltersGap = SpaceRole.step16
    static let filtersToListGap = SpaceRole.step12
    /// Below `compactBelowHeight` every gap of that rhythm is 12 (mock S97).
    static let headerToHeroGapShort = SpaceRole.step12
    /// Every card's, tile's and the panel's side inset, so text shares one edge per column (293 and 893 at 1440, mock D47).
    static let cardSideInset = SpaceRole.step20
    /// Window steps (mock S92 to S97): below 1360 wide the icon rail, below 1100 wide the panel is a sheet, below 700 high
    /// the short layout (`TypeRole.heroCompact`).
    static let compactBelowWidth: CGFloat = 1360
    static let sheetBelowWidth: CGFloat = 1100
    static let compactBelowHeight: CGFloat = 700
    /// The panel as a sheet from the right below `sheetBelowWidth` (`min(460px, 100%)`), over `ColorRole.sheetScrimFill`.
    static let panelSheetWidth: CGFloat = 460

    /// The sidebar, main padding, list and Agents list widths at a window width.
    static func sidebarColumn(windowWidth: CGFloat) -> CGFloat { windowWidth < compactBelowWidth ? iconRailWidth : mockSidebarWidth }
    static func mainSidePadding(windowWidth: CGFloat) -> CGFloat {
        windowWidth < compactBelowWidth ? mainSidePaddingCompact : mainSidePadding
    }
    static func listColumn(windowWidth: CGFloat) -> CGFloat {
        windowWidth < compactBelowWidth ? listColumnWidthCompact : listColumnWidth
    }
    static func agentsList(windowWidth: CGFloat) -> CGFloat {
        windowWidth < compactBelowWidth ? agentsListWidthCompact : agentsListWidth
    }
}
