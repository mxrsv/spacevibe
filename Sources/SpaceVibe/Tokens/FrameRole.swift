import SwiftUI

// The window frame's own metrics (RB-S3): the sidebar, the toolbar and the help popover, read from the reference mock's
// `src/style.css` (`~/scratch/spacevibe-reins/2026-11-20-redesign-v2`). The design-system spec's DS-R3 names the clearances
// and the inspector widths (`SpaceRole`, `InspectorWidth`); these are the frame metrics it did not name yet. A metric that
// differs by look takes the look as an argument, like `RadiusRole`.

enum FrameRole {
    /// The sidebar column, inset included: `.desk{--sw:240px}` and `.desk[data-look=solid]{--sw:224px}` (style.css:56-57).
    static func sidebarWidth(_ look: MaterialLook) -> CGFloat { look == .glass ? 240 : 224 }

    /// The toolbar strip over the content: `.tb{height:60px}` and `.desk[data-look=solid] .tb{height:52px}` (style.css:89, 94).
    /// The overlay inspector starts below it (`.in.ov{top:60px}`, style.css:482).
    static func toolbarHeight(_ look: MaterialLook) -> CGFloat { look == .glass ? 60 : 52 }

    /// The toolbar's controls start this far down its strip: `.tb{padding:12px 12px 0}` in Glass, none in Solid
    /// (`.desk[data-look=solid] .tb{padding-top:0}`, style.css:89, 94). With `toolbarRowHeight` it makes `toolbarHeight`.
    static func toolbarTopInset(_ look: MaterialLook) -> CGFloat { look == .glass ? 12 : 0 }

    /// The row the toolbar's controls are centred in: `toolbarHeight` less `toolbarTopInset` (48 in Glass, 52 in Solid), so
    /// every page's controls share one centre line (36 in Glass, 26 in Solid).
    static func toolbarRowHeight(_ look: MaterialLook) -> CGFloat { look == .glass ? 48 : 52 }

    /// The toolbar's primary or destructive button keeps this one width, so its label never moves the controls beside it
    /// (RD-R17 Layout): `.dst.slot,.pri.slot,span.slot{min-width:196px;max-width:196px}` (style.css:523).
    static let toolbarSlotWidth: CGFloat = 196

    /// The toolbar's trailing padding: `.tb{padding:12px 12px 0}` (style.css:89).
    static let toolbarTrailingInset: CGFloat = SpaceRole.step12

    /// The toolbar's trailing group, pinned to the window's right edge on every page (RD57): the search field (176) or its
    /// folded icon button (32), the inspector button (32) and the slot (196), 8 apart (`.tb` gap). A page without a search or
    /// an inspector keeps their places, so the group is this wide everywhere.
    static func toolbarTrailingGroupWidth(searchFolds: Bool) -> CGFloat {
        (searchFolds ? SizeRole.controlRegular : BlockRole.searchFieldWidth) + SpaceRole.step8 + SizeRole.controlRegular
            + SpaceRole.step8 + toolbarSlotWidth
    }

    /// One sidebar page item: `.nv{height:32px}` and `.desk[data-look=solid] .nv{height:30px}` (style.css:72-73).
    static func sidebarItemHeight(_ look: MaterialLook) -> CGFloat { look == .glass ? 32 : 30 }

    /// A sidebar page item's corner: `.nv{border-radius:calc(var(--r-sb) - 8px)}` (18 − 8 = 10 in Glass) and
    /// `.desk[data-look=solid] .nv{border-radius:var(--r6)}` (style.css:72-73).
    static func sidebarItemCorner(_ look: MaterialLook) -> CornerRole {
        .radius(look == .glass ? RadiusRole.step10 : RadiusRole.step6)
    }

    /// The Settings item at the sidebar's foot: `.sbf button{border-radius:var(--r8)}` (style.css:82).
    static let sidebarFootCorner = CornerRole.radius(RadiusRole.step8)

    /// The Settings window's width (`style.css` `.sw{width:660px}`, style.css:290).
    static let settingsWindowWidth: CGFloat = 660

    /// The Settings window's pane body is at least this tall, so switching panes never resizes the window much
    /// (`.sbody{min-height:380px}`, style.css:302).
    static let settingsBodyMinHeight: CGFloat = 380

    /// One Settings pane tab is at least this wide (`.panes b{min-width:74px}`, style.css:298).
    static let paneTabMinWidth: CGFloat = 74

    /// The sidebar's top, where the window's traffic lights sit: `.lights{height:52px}` (style.css:67).
    static let trafficLightClearance: CGFloat = 52

    /// Where the centre of the window's first traffic light (close) sits, as the same distance from the window's left and
    /// top edges: in the mock the lights are the first thing in the floating sidebar, `.sb{margin:8px;padding:0 8px}`
    /// then `.lights{height:52px;padding:0 12px}` with 12 pt dots, so the close dot's centre is 8 + 8 + 12 + 6 = 34 across
    /// and 8 + 52 / 2 = 34 down in Glass, and 0 + 8 + 12 + 6 = 26 both ways in Solid (no inset). The system's own place for
    /// a hidden title bar is a centre near 16, which puts the buttons on the glass sidebar's rounded corner (RB-F4).
    /// `FrameWindowButtons` moves the real buttons there and keeps the system's spacing between them.
    static func trafficLightCenter(_ look: MaterialLook) -> CGFloat { look == .glass ? 34 : 26 }

    /// With the sidebar hidden (RD47) the toolbar starts after the window's traffic lights, as a macOS toolbar does when its
    /// sidebar collapses: the three system buttons (14 pt, 23 pt apart on macOS 26 and 27) placed at
    /// `trafficLightCenter` end at 87 in Glass and 79 in Solid, and the toolbar keeps at least the toolbar's 12 pt gap after them.
    static func trafficLightsWidth(_ look: MaterialLook) -> CGFloat { look == .glass ? 100 : 92 }
}

// The dark mock's window skeleton (PT-R3; `system.md` sections 1, 2 and 6 of the mock set, `base.css` `--side`, `--pad`,
// `--list`, `--list-wide` and the compact media queries). Layer 3 of the port builds the frame on these; the metrics above
// belong to the frame it replaces.
extension FrameRole {
    /// The sidebar column (`--side`), and the icon rail it becomes below `compactBelowWidth` (mock S92).
    static let mockSidebarWidth: CGFloat = 240
    static let iconRailWidth: CGFloat = 76
    /// The main column's side padding (`--pad`): 32, 24 below `compactBelowWidth`.
    static let mainSidePadding = SpaceRole.step32
    static let mainSidePaddingCompact = SpaceRole.step24
    /// The main column's bottom padding.
    static let mainBottomPadding = SpaceRole.step24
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
