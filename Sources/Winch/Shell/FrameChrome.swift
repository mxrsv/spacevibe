import Observation
import SwiftUI

/// Where the right panel is drawn (PT-R3, mock S96).
enum InspectorPresentation: Equatable, Sendable {
    /// The page has none, or the sheet is closed.
    case hidden
    /// The panel column beside the list, at `FrameRole.sheetBelowWidth` and wider: always shown on a page that has one.
    case docked
    /// Narrower: a sheet from the right over the list, open only while a row was opened (a click, Return, ⌘I) until Esc or
    /// its close button, and only while the panel holds one item or the removal review (mock S96).
    case sheet
}

/// The panel's open state. Pure: every answer is a function of the window width, so the 1100 pt rule is tested alone.
///
/// - At 1100 pt and wider the panel is docked and always shown (the mock has no way to hide it).
/// - Below, it starts closed and opens as a sheet; Esc closes it. Arrows never open it (RD-R16). An idle panel (the task
///   lists, the Agents pins) has no sheet: it stays hidden even when opened (mock S96).
/// - Another page closes the sheet (its selection starts empty, RD41).
struct FrameInspectorState: Equatable, Sendable {
    var isSheetOpen = false

    static func isSheetWidth(_ windowWidth: CGFloat) -> Bool {
        windowWidth < FrameRole.sheetBelowWidth
    }

    func presentation(windowWidth: CGFloat, pageHasInspector: Bool, panelIsIdle: Bool = false) -> InspectorPresentation {
        guard pageHasInspector else { return .hidden }
        if Self.isSheetWidth(windowWidth) { return isSheetOpen && !panelIsIdle ? .sheet : .hidden }
        return .docked
    }

    /// ⌘I: opens or closes the sheet below 1100 pt; a docked panel stays.
    func toggled(windowWidth: CGFloat) -> FrameInspectorState {
        Self.isSheetWidth(windowWidth) ? FrameInspectorState(isSheetOpen: !isSheetOpen) : self
    }

    /// A row click or Return on a selected row: shows the panel at any width.
    func opened(windowWidth: CGFloat) -> FrameInspectorState {
        FrameInspectorState(isSheetOpen: Self.isSheetWidth(windowWidth))
    }

    /// Esc, the sheet's close button, or the window growing past 1100 pt: the sheet closes; a docked panel stays.
    func closingSheet() -> FrameInspectorState { FrameInspectorState(isSheetOpen: false) }
}

/// Where the frame's regions go for one page (PT-R3; `system.md` sections 2 and 6). Pure: every value is a function of the
/// window size, the collapsed sidebar and the panel's presentation, so the tests can ask it for every page and see that only
/// the split changes by page.
///
/// - The sidebar is 240 wide, or the 76 pt icon rail below 1360 wide or while it is collapsed (⌃⌘S, the brand row's toggle).
/// - The main column has 32 at its sides (24 on the rail) and 24 at its bottom (16 below 700 high).
/// - A page with a panel splits the column into the list (584, 520 below 1360) and the panel (the rest), 16 apart; below
///   1100 the list takes the column and the panel is a sheet `min(460, column)` wide over it.
struct FrameRegionLayout: Equatable, Sendable {
    let isRail: Bool
    /// The sidebar column: 240, or 76 as the icon rail.
    let sidebarWidth: CGFloat
    /// The main column's side padding.
    let mainPadding: CGFloat
    let bottomPadding: CGFloat
    /// Below 700 high (mock S97): no subtitle, the sidebar search and workspace card hidden, tighter gaps.
    let isShort: Bool
    /// Below 1360 wide or below 700 high (`system.md` section 6): a list card that scrolls fades at its bottom (S98). The
    /// collapsed sidebar alone does not make the window compact.
    let isCompact: Bool
    let presentation: InspectorPresentation
    /// The main column inside its padding.
    let mainColumnWidth: CGFloat
    /// The page body's column: the list column beside a docked panel, else the whole main column.
    let listWidth: CGFloat
    /// The panel's width, docked or as the sheet; 0 while hidden.
    let panelWidth: CGFloat
    /// From the header to the first block under it, and from the filter row to the body.
    let headerGap: CGFloat
    let filtersGap: CGFloat
    /// From the filter row to the list on a page with a hero row (12, mock D47).
    let listGap: CGFloat

    /// `wideList`: the Agents page's list column (`.split-agents`, 680 or 560) instead of the split's 584 or 520.
    static func make(presentation: InspectorPresentation, windowWidth: CGFloat, windowHeight: CGFloat,
                     isSidebarCollapsed: Bool, wideList: Bool = false) -> FrameRegionLayout {
        let rail = isSidebarCollapsed || windowWidth < FrameRole.compactBelowWidth
        let sidebar = rail ? FrameRole.iconRailWidth : FrameRole.mockSidebarWidth
        let padding = FrameRole.mainSidePadding(windowWidth: windowWidth)
        let short = windowHeight > 0 && windowHeight < FrameRole.compactBelowHeight
        let column = max(0, windowWidth - sidebar - 2 * padding)
        let list: CGFloat, panel: CGFloat
        switch presentation {
        case .docked:
            list = min(column, wideList ? FrameRole.agentsList(windowWidth: windowWidth) : FrameRole.listColumn(windowWidth: windowWidth))
            panel = max(0, column - list - FrameRole.splitGap)
        case .sheet:
            list = column
            panel = min(FrameRole.panelSheetWidth, column)
        case .hidden:
            list = column
            panel = 0
        }
        return FrameRegionLayout(
            isRail: rail, sidebarWidth: sidebar, mainPadding: padding,
            bottomPadding: short ? FrameRole.mainBottomPaddingShort : FrameRole.mainBottomPadding, isShort: short,
            isCompact: short || windowWidth < FrameRole.compactBelowWidth,
            presentation: presentation, mainColumnWidth: column, listWidth: list, panelWidth: panel,
            headerGap: short ? FrameRole.headerToHeroGapShort : FrameRole.headerToHeroGap,
            filtersGap: short ? FrameRole.headerToHeroGapShort : FrameRole.heroToFiltersGap,
            listGap: short ? FrameRole.headerToHeroGapShort : FrameRole.filtersToListGap)
    }
}

/// The frame's own view state, beside the route (`FrameRouter`): the panel sheet, the window size, the collapsed sidebar and
/// the row the keyboard moved the selection to (the RD29 focus bar shows only there, as the mock's `kbdId`). It is not the
/// store (AR3): nothing here is data. `AppFrame` owns it; regions read it from the environment and the menu bar from the
/// focused scene.
@MainActor
@Observable
final class FrameChrome {
    private(set) var inspector = FrameInspectorState()
    private(set) var windowWidth: CGFloat = 0
    private(set) var windowHeight: CGFloat = 0
    /// Whether the page showing has a panel (its region gave one).
    var pageHasInspector = false
    /// Whether that panel is idle (`FramePageContent.panelIsIdle`): below 1100 pt it has no sheet.
    var pagePanelIsIdle = false
    /// Whether the page showing has a search field (its region named what it finds), so ⌘F has something to focus.
    var pageHasSearch = false
    /// Whether a page's dialog covers the window (`FramePageContent.dialog`): the menu bar's commands wait for it.
    var isDialogOpen = false
    /// The row an arrow key moved the selection to (`frameListKeys`); nil after a pointer click, on another page and when the
    /// list loses focus. Only that row draws the focus bar.
    var keyboardRow: String?
    /// The sidebar collapsed to the icon rail (RD47, ⌃⌘S or the brand row's toggle). The window keeps the choice across
    /// launches (`AppFrame` stores it per window with `@SceneStorage`). Below 1360 wide the rail shows either way.
    var isSidebarHidden = false
    /// Bumped whenever the page's list should take the keyboard focus (`focusList()`); the list reads it through
    /// `frameListKeys`.
    private(set) var listFocusRequest = 0
    /// The page the frame shows, set when the route's page changes (`pageChanged(to:)`).
    private(set) var shownPage: FramePage?
    /// The page the sheet was opened on: another page never draws it, not even in the first render after the page changed,
    /// before `pageChanged(to:)` closes it (RB-F4).
    private var sheetPage: FramePage?

    init(page: FramePage? = nil) {
        shownPage = page
    }

    /// The menu bar's view of the panel: the page showing, with what its region last gave.
    var presentation: InspectorPresentation {
        presentation(on: shownPage, hasInspector: pageHasInspector, panelIsIdle: pagePanelIsIdle)
    }

    /// Where `page`'s panel is drawn, from what the page gives in this very render (`hasInspector`). The frame asks this
    /// instead of `presentation`, whose `pageHasInspector` follows a page change one render late (RB-F4).
    func presentation(on page: FramePage?, hasInspector: Bool, panelIsIdle: Bool = false) -> InspectorPresentation {
        let shown = inspector.presentation(windowWidth: windowWidth, pageHasInspector: hasInspector, panelIsIdle: panelIsIdle)
        guard shown == .sheet, let sheetPage, sheetPage != page else { return shown }
        return .hidden
    }

    var isInspectorShown: Bool { presentation != .hidden }

    /// Whether ⌘I does anything now: only below 1100 pt, where the panel is a sheet, and only on a panel that is not idle.
    var canToggleInspector: Bool { pageHasInspector && !pagePanelIsIdle && FrameInspectorState.isSheetWidth(windowWidth) }

    /// The frame's regions for `page` in this render, from what the page gives now (`hasInspector`, `panelIsIdle`).
    func layout(on page: FramePage, hasInspector: Bool, panelIsIdle: Bool = false) -> FrameRegionLayout {
        FrameRegionLayout.make(presentation: presentation(on: page, hasInspector: hasInspector, panelIsIdle: panelIsIdle),
                               windowWidth: windowWidth,
                               windowHeight: windowHeight, isSidebarCollapsed: isSidebarHidden, wideList: page.hasWideList)
    }

    /// The width a page's body gets: the list column beside the docked panel on a page that has one, else the main column.
    /// Whether the panel docks depends on the window only, never on the page shown before (RB-F4): a region measuring its
    /// columns in the first render after a page change gets the same answer as in the next.
    func listWidth(hasInspector: Bool) -> CGFloat {
        let docked = hasInspector && !FrameInspectorState.isSheetWidth(windowWidth)
        return FrameRegionLayout.make(presentation: docked ? .docked : .hidden, windowWidth: windowWidth, windowHeight: windowHeight,
                                      isSidebarCollapsed: isSidebarHidden).listWidth
    }

    /// The brand row's toggle and ⌃⌘S.
    func toggleSidebar() { isSidebarHidden.toggle() }

    /// The button's and the menu item's title for the state now.
    var sidebarCommandTitle: String { Self.sidebarCommandTitle(hidden: isSidebarHidden) }

    static func sidebarCommandTitle(hidden: Bool) -> String { hidden ? "Show Sidebar" : "Hide Sidebar" }

    func setWindowWidth(_ width: CGFloat) {
        let wasSheetWidth = FrameInspectorState.isSheetWidth(windowWidth)
        windowWidth = width
        if wasSheetWidth != FrameInspectorState.isSheetWidth(width) { inspector = inspector.closingSheet() }
    }

    func setWindowHeight(_ height: CGFloat) { windowHeight = height }

    /// ⌘I.
    func toggleInspector() {
        inspector = inspector.toggled(windowWidth: windowWidth)
        sheetPage = shownPage
    }

    /// A row click (regions call it) or Return on a selected row.
    func openInspector() {
        inspector = inspector.opened(windowWidth: windowWidth)
        sheetPage = shownPage
    }

    /// Return on a selected row: opens the panel as a click does, but, as ⌘I, never on an idle panel (it has no sheet, and
    /// an open sheet would appear later by itself). False when it did nothing, so the key goes on.
    @discardableResult
    func openInspectorByKey() -> Bool {
        guard pageHasInspector, !pagePanelIsIdle else { return false }
        openInspector()
        return true
    }

    /// The select-mode header button (`FrameSelectButton`): opens the sheet with the review where
    /// `FrameHeaderButton.press` says so, else runs `toggle`.
    func pressSelectButton(isSelecting: Bool, ticked: Int, toggle: () -> Void) {
        switch FrameHeaderButton.press(isSelecting: isSelecting, ticked: ticked, windowWidth: windowWidth) {
        case .review: openInspector()
        case .toggle: toggle()
        }
    }

    /// A row click: the selection moved by pointer, so no row shows the focus bar.
    func pointerSelected() { keyboardRow = nil }

    /// Gives the page's list the keyboard focus: the frame calls it when a page opens and when a dialog, the panel sheet or
    /// the search field gives the focus back, so ↑↓, j/k and Space act on the list without a click first.
    func focusList() { listFocusRequest += 1 }

    /// Esc and the sheet's close button: closes the panel sheet. False when nothing was open, so the key goes on.
    @discardableResult
    func closeOverlays() -> Bool {
        let wasOpen = presentation == .sheet
        inspector = inspector.closingSheet()
        return wasOpen
    }

    func pageChanged(to page: FramePage? = nil) {
        if let page { shownPage = page }
        inspector = inspector.closingSheet()
        keyboardRow = nil
    }
}

/// The selection binding the list keys move (`frameListKeys`): it reads the route and writes through the page's own `select`
/// when given, else the router's.
@MainActor
enum FrameListKeys {
    static func selection(router: FrameRouter, select: ((String?) -> Void)?) -> Binding<String?> {
        Binding(get: { router.route.selection }, set: { id in if let select { select(id) } else { router.select(id) } })
    }
}

extension View {
    /// The list keys of a page (RD39, RD-R16): ↑↓ and j/k move the route's selection over `rows` (the rows shown, in order)
    /// through the one selection rule, `ListSelection` with `listKeyboardSelection`, and the moved-to row shows the RD29
    /// focus bar (`chrome.keyboardRow`). Arrows never open the inspector; Return does, at the frame (`AppFrame`). A region
    /// applies it on its list and draws `ItemRow(isKeyboardFocused: chrome.keyboardRow == row.id)`; a click selects through the
    /// router and clears the bar (`chrome.pointerSelected()`). `select` is the page's own selection call when it does more
    /// than the router's (Skills and Subagents collapse the description), the same one its clicks use.
    func frameListKeys(rows: [String], router: FrameRouter, chrome: FrameChrome, select: ((String?) -> Void)? = nil) -> some View {
        listKeyboardSelection(ids: rows, selection: FrameListKeys.selection(router: router, select: select),
                              keyboardRow: Binding(get: { chrome.keyboardRow }, set: { chrome.keyboardRow = $0 }),
                              focusRequest: chrome.listFocusRequest, revealRequest: router.revision)
    }

    /// RD44 on a page's list: `rows` are the ids it shows, in order (the same list `frameListKeys` takes). When the page
    /// opens, and whenever its selection is not among them (a filter, the scope or the search hid it, or a write removed
    /// it), the router selects the first, so the inspector shows that row (`FrameRouter.keepSelection`). `select` is the
    /// page's own selection call when it does more than the router's.
    func frameFirstRowSelection(page: FramePage, rows: [String], router: FrameRouter,
                                select: ((String?) -> Void)? = nil) -> some View {
        onChange(of: FrameFirstRowInput(page: router.route.page, selection: router.route.selection, rows: rows), initial: true) {
            router.keepSelection(onPage: page, among: rows, select: select)
        }
    }
}

/// What the first-row rule watches: a change in any of these may leave the page without a selected row it shows.
private struct FrameFirstRowInput: Equatable {
    let page: FramePage
    let selection: String?
    let rows: [String]
}
