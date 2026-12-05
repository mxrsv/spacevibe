import AppKit
import SwiftUI

/// The app's window root: the dark mock's window skeleton (PT-R3, `system.md` sections 2 and 6). The sidebar (240, or the
/// 76 pt icon rail), and the main column with the page header, the page's filter row and the split of the page's body and
/// its right panel, docked from 1100 pt and a sheet from the right below (mock S96); above them all the page's dialog
/// (RD-R16).
///
/// The app owns the `FrameModel` (`SpaceVibeApp`) and hands the same one to this window and the Journal; a
/// screenshot makes its own. The store reads at first appearance, on app activation and on ⌘R (`FrameCommands`). Each region
/// hands its page's parts through `content`; a region not built yet is `FramePageContent.notBuilt`. The look is decided once
/// here (`frameLookRoot`, AR8), the toasts of the write path show here (`FrameToastHost`), and so do every anchored popover
/// and menu of the pages (`overlayHost`).
struct AppFrame: View {
    typealias PageContent = @MainActor (FramePage, FrameModel) -> FramePageContent

    @State private var model: FrameModel
    @State private var chrome: FrameChrome
    private let forcedLook: MaterialLook?
    private let sidebarValues: FrameSidebarValues?
    private let content: PageContent

    /// - `model`: the app's (`SpaceVibeApp`) or a screenshot's.
    /// - `look`: pins Glass or Solid (a screenshot); nil decides from the OS and Reduce Transparency.
    /// - `sidebarValues`: fixed values (a screenshot); nil reads them from the store.
    /// - `sidebarHidden`: a screenshot of the collapsed sidebar (RD47); the app reads the window's stored state instead.
    /// - `inspectorOpen`: a screenshot below 1100 pt with the panel sheet open (mock S96); the app opens it by a row click,
    ///   Return or ⌘I.
    /// - `windowSize`: a screenshot's window, known before the first layout (see the next initializer). A window lays out
    ///   again once its size is known, so the app passes nil.
    @MainActor
    init(model: FrameModel, look: MaterialLook? = nil, sidebarValues: FrameSidebarValues? = nil, sidebarHidden: Bool = false,
         inspectorOpen: Bool = false, windowSize: CGSize? = nil,
         content: @escaping PageContent = { page, model in .region(page, model: model) }) {
        _model = State(initialValue: model)
        let chrome = FrameChrome(page: model.router.route.page)
        chrome.isSidebarHidden = sidebarHidden
        if let windowSize {
            chrome.setWindowWidth(windowSize.width)
            chrome.setWindowHeight(windowSize.height)
        }
        if inspectorOpen { chrome.openInspector() }
        _chrome = State(initialValue: chrome)
        forcedLook = look
        self.sidebarValues = sidebarValues
        self.content = content
    }

    /// A frame with a model of its own on `page`, over `env`'s core and toasts (a screenshot). `windowSize` seeds the window's
    /// size before the first layout: `ImageRenderer` draws one frame and keeps the line a text got in a first pass made before
    /// the size was known. At width 0 the panel is not docked, so a long name fitted the whole column uncut and then drew past
    /// the narrower list (`clean-long`). An `NSHostingView` lays the text out again and cuts it.
    @MainActor
    init(page: FramePage = .inbox, env: AppEnvironment? = nil, look: MaterialLook? = nil,
         sidebarValues: FrameSidebarValues? = nil, windowSize: CGSize? = nil, inspectorOpen: Bool = false,
         content: @escaping PageContent = { page, model in .region(page, model: model) }) {
        let env = env ?? .shared
        self.init(model: FrameModel(core: env.goCore, toasts: env.toasts, route: FrameRoute(page: page)), look: look,
                  sidebarValues: sidebarValues, inspectorOpen: inspectorOpen, windowSize: windowSize, content: content)
    }

    var body: some View {
        FrameWindow(model: model, chrome: chrome, sidebarValues: sidebarValues, content: content)
            .frameLookRoot(forced: forcedLook)
            .environment(chrome)
            .focusedSceneValue(\.frameCommandTarget, FrameCommandTarget(model: model, chrome: chrome))
            .task { await model.store.start() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                Task { await model.store.refresh() }
            }
    }
}

/// Where keyboard focus goes when the overlay inspector or a dialog opens and closes (RD-R16 Dialogs: focus moves in and
/// returns).
enum FrameFocusTarget: Hashable {
    case content, inspector, dialog

    /// Where the focus goes back to when the dialog closes: where it was before it opened, the list when that was nothing or
    /// the dialog itself.
    static func returning(to before: FrameFocusTarget?) -> FrameFocusTarget {
        guard let before, before != .dialog else { return .content }
        return before
    }
}

private struct FrameWindow: View {
    let model: FrameModel
    let chrome: FrameChrome
    let sidebarValues: FrameSidebarValues?
    let content: AppFrame.PageContent
    @Environment(ToastCenter.self) private var toasts
    @FocusedValue(\.frameRowActions) private var rowActions
    @FocusState private var focus: FrameFocusTarget?
    @State private var focusBeforeDialog: FrameFocusTarget?
    /// The header search unfolded from its icon on the rail (S94), by a press or ⌘F.
    @State private var isSearchUnfolded = false
    /// The collapsed sidebar (RD47), kept per window across launches, as macOS keeps a window's sidebar state.
    @SceneStorage("frame.sidebarHidden") private var storedSidebarHidden = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isShotRendering) private var isShotRendering

    var body: some View {
        let page = model.router.route.page
        let parts = content(page, model)
        // RB-F4: every region's place from this page's own parts, never from the page before (`FrameRegionLayout`).
        let layout = chrome.layout(on: page, hasInspector: parts.inspector != nil, panelIsIdle: parts.panelIsIdle)
        let modal = parts.dialog != nil
        ZStack(alignment: .topLeading) {
            FrameWindowSurface(sidebarWidth: layout.sidebarWidth)
            HStack(spacing: 0) {
                FrameSidebar(current: page, values: sidebarValues ?? .from(model.store), footer: .from(model.store),
                             rail: layout.isRail, short: layout.isShort, isCollapsed: chrome.isSidebarHidden,
                             open: { model.router.open($0) }, search: { model.search.requestFocus() },
                             toggle: { chrome.toggleSidebar() },
                             openAgentSettings: { model.router.go(to: FrameRoute(page: .settings, selection: SettingsPane.clis.rawValue)) })
                    .frame(width: layout.sidebarWidth)
                main(page: page, parts: parts, layout: layout, modal: modal)
                    .environment(\.isCompactWindow, layout.isCompact)
                    .padding(.horizontal, layout.mainPadding)
                    .padding(.bottom, layout.bottomPadding)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .animation(reduceMotion ? nil : .easeOut(duration: MotionRole.sidebarDuration), value: layout.isRail)
            .accessibilityHidden(modal)
            // The write path's toasts (AR4): above the list and the panel sheet, bottom centre of the list column, so the
            // panel's action bar stays clear (the mock's `.ov-toast`).
            FrameToastHost(placement: .column(leading: layout.sidebarWidth + layout.mainPadding, width: layout.listWidth))
            // The page's dialog over everything, its scrim on the whole window (RD-R16, the mock's `.scrim`).
            if let dialog = parts.dialog {
                dialog.content
                    .focusable()
                    .focused($focus, equals: .dialog)
                    .focusEffectDisabled()
                    .id(dialog.id)
            }
        }
        .overlayHost()
        .ignoresSafeArea()
        .frameWindowBackground()
        // The traffic lights in the sidebar's light row, as the mock draws them.
        .frameWindowButtons()
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            chrome.setWindowWidth(size.width)
            chrome.setWindowHeight(size.height)
        }
        .onAppear {
            // A shot draws the state it was given; the app takes the window's stored one.
            if !isShotRendering, chrome.isSidebarHidden != storedSidebarHidden { chrome.isSidebarHidden = storedSidebarHidden }
            // The window opens with its list holding the keyboard.
            chrome.focusList()
        }
        .onChange(of: chrome.isSidebarHidden) { _, hidden in if !isShotRendering { storedSidebarHidden = hidden } }
        .onChange(of: parts.inspector != nil, initial: true) { _, has in chrome.pageHasInspector = has }
        .onChange(of: parts.panelIsIdle, initial: true) { _, idle in chrome.pagePanelIsIdle = idle }
        .onChange(of: parts.searchItems != nil, initial: true) { _, has in chrome.pageHasSearch = has }
        .onChange(of: model.search.focusRequest) { isSearchUnfolded = true }
        .onChange(of: parts.dialog?.id, initial: true) { old, new in
            chrome.isDialogOpen = new != nil
            if new != nil, old == nil { focusBeforeDialog = focus }
            if new != nil { focus = .dialog }
            if new == nil, old != nil {
                let target = FrameFocusTarget.returning(to: focusBeforeDialog)
                focus = target
                // Back to the page: its list takes the keys, not the wrapper around it.
                if target == .content { chrome.focusList() }
            }
        }
        // The search is cleared by the router itself, before the new page's first-row rule runs (`FrameRouter.open`).
        .onChange(of: page) {
            chrome.pageChanged(to: page)
            isSearchUnfolded = false
            // The list of the page before is gone and took the focus with it: the new page's list takes the keys.
            chrome.focusList()
        }
        .onChange(of: layout.presentation) { old, new in
            let opened = new == .sheet, closed = old == .sheet && !opened
            if opened { focus = .inspector }
            if closed {
                focus = .content
                chrome.focusList()
            }
        }
        // Esc closes the dialog first, then the panel sheet; popovers and menus close themselves on Esc.
        .onExitCommand {
            switch FrameEscape.target(hasDialog: modal, presentation: layout.presentation) {
            case .dialog: parts.dialog?.cancel()
            case .overlays, .nothing: chrome.closeOverlays()
            }
        }
        // Z undoes the newest write (RD39). This root is an ancestor of the header's search field, and SwiftUI offers a key
        // press here before the field inserts it, so a z typed while text is edited is left to the field. A dialog waits.
        .onKeyPress(keys: ["z"]) { press in
            guard FramePlainKeys.undoMayAct(modifiers: press.modifiers, isModal: modal, firstResponder: NSApp.keyWindow?.firstResponder),
                  toasts.canUndoByKey else { return .ignored }
            toasts.undoKey()
            return .handled
        }
    }

    /// The main column: the header, the page's filter row, then the split.
    private func main(page: FramePage, parts: FramePageContent, layout: FrameRegionLayout, modal: Bool) -> some View {
        // Header 24 hero 16 filters 12 list (mock D47); a split straight under the hero row is 16 below it.
        let hasHero = parts.hero != nil
        let filtersTop = hasHero ? layout.filtersGap : layout.headerGap
        let splitTop = switch (hasHero, parts.filters != nil) {
        case (true, true): layout.listGap
        case (true, false), (false, true): layout.filtersGap
        case (false, false): layout.headerGap
        }
        return VStack(alignment: .leading, spacing: 0) {
            PageTitleBar(icon: page.icon, title: page.title, subtitle: page.subtitle, short: layout.isShort) {
                if let items = parts.searchItems { search(items: items, folds: layout.isRail) }
                if let button = parts.headerButton { button }
            }
            if let hero = parts.hero {
                hero.padding(.top, layout.headerGap)
            }
            if let filters = parts.filters {
                HStack(spacing: SpaceRole.step8) { filters }
                    .frame(height: SizeRole.pillHeight)
                    .padding(.top, filtersTop)
            }
            split(parts: parts, layout: layout, modal: modal)
                .padding(.top, splitTop)
        }
    }

    private func search(items: String, folds: Bool) -> some View {
        @Bindable var search = model.search
        return HeaderSearchBox(placeholder: "Search \(items)", text: $search.text,
                               compact: folds && search.text.isEmpty && !isSearchUnfolded,
                               focusRequest: search.focusRequest, focusOnAppear: isSearchUnfolded,
                               onExpand: { isSearchUnfolded = true },
                               onLeave: {
                                   isSearchUnfolded = false
                                   chrome.focusList()
                               })
    }

    /// The page's body and its panel: docked beside the list from 1100 pt, a sheet from the right over the list below.
    private func split(parts: FramePageContent, layout: FrameRegionLayout, modal: Bool) -> some View {
        let docked = layout.presentation == .docked
        return ZStack(alignment: .topTrailing) {
            HStack(alignment: .top, spacing: FrameRole.splitGap) {
                listColumn(parts: parts, modal: modal)
                    .frame(width: docked ? layout.listWidth : nil)
                    .frame(maxWidth: docked ? nil : .infinity, maxHeight: .infinity, alignment: .topLeading)
                if docked, let inspector = parts.inspector {
                    Group {
                        if parts.ownsPanel { inspector } else { RightPanel(scrolls: true) { inspector } }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Inspector")
                }
            }
            if layout.presentation == .sheet, let inspector = parts.inspector {
                // A click on the scrim closes the sheet as Esc does.
                PanelSheet(onScrimTap: { chrome.closeOverlays() }) {
                    if parts.ownsPanel {
                        inspector.environment(\.isPanelSheet, true)
                    } else {
                        RightPanel(scrolls: true, isSheet: true) {
                            HStack(spacing: SpaceRole.step8) {
                                if let actions = parts.overlayActions { actions }
                                Spacer(minLength: 0)
                                CommandButton("Close (Esc)", icon: .x, size: .icon) { chrome.closeOverlays() }
                            }
                            inspector
                        }
                    }
                }
                .focusable(!modal)
                .focused($focus, equals: .inspector)
                .focusEffectDisabled()
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Inspector")
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func listColumn(parts: FramePageContent, modal: Bool) -> some View {
        parts.body
            .focusable(!modal)
            .focused($focus, equals: .content)
            .focusEffectDisabled()
            // Return opens the panel on the selected row (RD-R16), never an idle one (as ⌘I); a region's list keys do the same.
            .onKeyPress(.return) {
                guard model.router.route.selection != nil, parts.inspector != nil, chrome.openInspectorByKey() else { return .ignored }
                return .handled
            }
            // A row action's plain letter (S for Stop, RD39) acts only while the list has the focus, so typing in the search
            // field never fires it; the Item menu shows those actions without the key.
            .onKeyPress(characters: .letters) { press in
                guard FramePlainKeys.rowLetterMayAct(isModal: modal, firstResponder: NSApp.keyWindow?.firstResponder),
                      let action = FrameRowAction.plainKey(press.characters, modifiers: press.modifiers,
                                                           in: rowActions?.actions ?? []) else { return .ignored }
                action.perform()
                return .handled
            }
    }
}
