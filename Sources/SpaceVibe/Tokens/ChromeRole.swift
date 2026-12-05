import SwiftUI

// The dark mock's chrome (PT-R2 part A): buttons, the sidebar and the page header. Values from the mock set's
// `src/base.css` (`.btn`, `.btn.sm`, `.btn.icon`, `.mini-add`, `.spin`, `.side`, `.lights`, `.brand`, `.logo`, `.side-search`,
// `kbd`, `nav a`, `.nav-label`, `.side-status`, `.ws`, `.head`, `.field`, `.kind-ic`, the compact media queries) and
// `src/overlay-parts.mjs` (`.btn.dng`, Stop). Spacing, radii and heights come from the scales in `LayoutRole.swift`; only
// the values those scales do not name are written here.

/// Stop's red tint (mock S109, `overlay-parts.mjs` `.btn.dng`): the one red button. At rest it is the red badge fill
/// (`criticalBadgeFill`) with `stateCritical` text; these are its hover and pressed steps.
extension ColorRoleValues {
    /// `.btn.dng:hover` fill.
    static let stopHoverFill = ColorRoleValue(dark: 0x442629, light: 0x442629)
    /// `.btn.dng:active` fill.
    static let stopPressedFill = ColorRoleValue(dark: 0x4C2A2E, light: 0x4C2A2E)
    /// `.btn.dng` border on hover or press.
    static let stopActiveBorder = ColorRoleValue(dark: 0x5A3034, light: 0x5A3034)
}

extension ColorRole {
    static let stopHoverFill = ColorRoleValues.stopHoverFill.color
    static let stopPressedFill = ColorRoleValues.stopPressedFill.color
    static let stopActiveBorder = ColorRoleValues.stopActiveBorder.color
}

extension TypeRole {
    /// A header button's label and an active nav item's label: the body size at 500 (`.btn` 14/500, `nav a.on`).
    static let buttonLabel = TypeRole.sidebarLabel
}

/// The chrome's metrics that the shared scales do not name.
enum ChromeRole {
    // Buttons (`.btn`, `.btn.sm`, `.btn.icon`)
    /// A header button is at least this wide (`.tools .btn{min-width:98px}`).
    static let headerButtonMinWidth: CGFloat = 98
    /// The header button's icon gap (`.btn` gap 8) and the small button's (`.btn.sm` gap 6).
    static let headerButtonGap = SpaceRole.step8
    static let smallButtonGap = SpaceRole.step6
    /// The icon in a button (14 and 15 became 16, mock Z-1).
    static let buttonIcon = SizeRole.icon16
    /// The caret after a small button's label (`sbtn(…, caret)`, `chevDown` 14).
    static let buttonCaret = SizeRole.icon14

    // The loading spinner (`.btn .spin`): 14 across, a 1.7 ring with its right quarter open, at 80%, one turn in 0.9 s.
    static let spinnerSide = SizeRole.icon14
    static let spinnerStroke: CGFloat = 1.7
    static let spinnerOpacity = 0.8
    static let spinnerArc: CGFloat = 0.75
    /// Where the open quarter starts: CSS `border-right` transparent leaves the arc from 45° above to 45° below the right.
    static let spinnerRestAngle = Angle.degrees(45)
    static let spinnerTurn: TimeInterval = 0.9

    // The Add (`.mini-add`): 24 high, 6 before the plus and 8 after the label, 4 between, a 1 pt dashed edge.
    static let addLeadingPadding = SpaceRole.step6
    static let addTrailingPadding = SpaceRole.step8
    static let addGap = SpaceRole.step4
    static let addIcon = SizeRole.icon12
    /// The dash of a 1 pt CSS `dashed` border as Chromium draws it: 3 on, 3 off.
    static let addDash: [CGFloat] = [3, 3]

    // Sidebar (`.side`: padding 0 12 12)
    static let sidebarSideInset = SpaceRole.step12
    static let sidebarBottomInset = SpaceRole.step12
    /// The traffic-light row (`.lights`): 40 high, dots 12 across 8 apart, 6 down and 8 in.
    static let trafficLightRowHeight = SizeRole.listRow
    static let trafficLightDot = SizeRole.icon12
    static let trafficLightGap = SpaceRole.step8
    static let trafficLightTop = SpaceRole.step6
    static let trafficLightLeading = SpaceRole.step8
    /// The brand row (`.brand`): 40 high, 6 in, 8 between; the 28 gradient logo with an 8 radius and a 16 glyph.
    static let brandRowHeight = SizeRole.listRow
    static let brandRowInset = SpaceRole.step6
    static let brandRowGap = SpaceRole.step8
    static let brandLogoSide: CGFloat = 28
    static let brandLogoCorner = RadiusRole.step8
    static let brandGlyph = SizeRole.icon16
    /// The logo's 145deg gradient, as unit points (CSS angles run clockwise from the top).
    static let brandGradientStart = UnitPoint(x: 0.213, y: 0.09)
    static let brandGradientEnd = UnitPoint(x: 0.787, y: 0.91)
    static let brandToggleIcon = SizeRole.icon16
    /// The sidebar search (`.side-search`): 40 high, 8 above and 12 below, 12 before and 8 after, 8 between.
    static let sidebarSearchHeight = SizeRole.listRow
    static let sidebarSearchTop = SpaceRole.step8
    static let sidebarSearchBottom = SpaceRole.step12
    static let sidebarSearchLeading = SpaceRole.step12
    static let sidebarSearchTrailing = SpaceRole.step8
    static let searchGap = SpaceRole.step8
    static let searchIcon = SizeRole.icon16
    /// `kbd`: 2 above and below, 6 beside, a 4 radius.
    static let keyHintVertical = SpaceRole.step2
    static let keyHintHorizontal = SpaceRole.step6
    static let keyHintCorner = RadiusRole.step4
    /// A nav item (`nav a`): 36 high, 12 in, 12 between, a 10 radius, a 17 icon; items 2 apart.
    static let navItemHeight = SizeRole.navItemHeight
    static let navItemInset = SpaceRole.step12
    static let navItemGap = SpaceRole.step12
    static let navItemCorner = RadiusRole.step10
    static let navIcon: CGFloat = 17
    static let navItemSpacing = SpaceRole.step2
    /// A state dot (`.dot`, 7) pulled 4 toward the count (`nav a .dot{margin-left:-4px}`), and the pending dot (5, at 70%).
    static let stateDot: CGFloat = 7
    static let stateDotPull = SpaceRole.step4
    static let pendingDot: CGFloat = 5
    static let pendingDotOpacity = 0.7
    /// On the icon rail the state dot sits on the icon: 7 from the top, 9 from the right of the item.
    static let railDotTop: CGFloat = 7
    static let railDotTrailing: CGFloat = 9
    /// A nav group label (`.nav-label`): padding 16 12 6; on the icon rail a hairline 12 above and below, 8 in.
    static let groupLabelTop = SpaceRole.step16
    static let groupLabelLeading = SpaceRole.step12
    static let groupLabelBottom = SpaceRole.step6
    static let railRuleVertical = SpaceRole.step12
    static let railRuleInset = SpaceRole.step8
    /// The status row (`.side-status`): 40 high, a top hairline, 12 in, 12 between.
    static let statusRowHeight = SizeRole.listRow
    static let statusRowInset = SpaceRole.step12
    static let statusRowGap = SpaceRole.step12
    /// The workspace card (`.ws`): padding 8, 12 on the left, 8 between, 6 between its two lines, a 14 radius, chevrons 14.
    static let workspacePadding = SpaceRole.step8
    static let workspaceLeading = SpaceRole.step12
    static let workspaceGap = SpaceRole.step8
    static let workspaceLineGap = SpaceRole.step6
    static let workspaceCorner = RadiusRole.step14
    static let workspaceChevron = SizeRole.icon14
    /// The card's sub-line box (`.ws-text{line-height:1.3}` at the caption size). The CSS border sits outside the padding
    /// here (the card has no fixed height), so the card adds `StrokeRole.hairline` to its padding.
    static let workspaceSummaryLine: CGFloat = 15.6

    // Page header (`.head`)
    /// 72 high with 16 above (56 and 12 below 700 high); the tools sit 4 lower, 8 apart, 24 from the title block.
    static let headerHeight = FrameRole.pageHeaderHeight
    static let headerHeightShort: CGFloat = 56
    static let headerTop = SpaceRole.step16
    static let headerTopShort = SpaceRole.step12
    static let headerToolsTop = SpaceRole.step4
    static let headerToolsGap = SpaceRole.step8
    static let headerGap = SpaceRole.step24
    /// The title line is 32 (`.head h1{height:32px}`), the icon tile 32 with an 8 radius and an 18 icon, 12 before the title.
    static let titleLineHeight: CGFloat = 32
    static let pageIconTileSide: CGFloat = 32
    static let pageIconTileCorner = RadiusRole.step8
    static let pageIcon: CGFloat = 18
    static let titleGap = SpaceRole.step12
    /// The subtitle sits 4 below on a 20 line.
    static let subtitleTop = SpaceRole.step4
    static let subtitleLineHeight = SpaceRole.step20
    /// The header search field (`.field`): 260 by 40, 12 in, 8 between; a 40 square below `FrameRole.compactBelowWidth`.
    static let headerSearchWidth = FrameRole.headerSearchWidth
    static let headerSearchHeight = SizeRole.listRow
    static let headerSearchInset = SpaceRole.step12
    static let fieldCorner = RadiusRole.step10
}
