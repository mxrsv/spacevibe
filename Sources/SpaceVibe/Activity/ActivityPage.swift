import SwiftUI

/// A fixed reading for the Activity page instead of the store's (a state shot): everything `ActivityPageInput` takes from the
/// store and the clock. The page state (tab, ticks, selection) still comes from the page.
struct ActivityPreview: Sendable {
    var clis: [CoreRegistryCLI]
    var sessions: [CoreActivitySession]
    /// Sessions of illustration CLIs: their registry id by session id (`ActivityPageInput.sessionCLIs`).
    var sessionCLIs: [String: String] = [:]
    var failures: [CoreActivityFailure]
    var hasReport = true
    var source: FrameSourceState? = .ready
    var figure: PageFigure
    var now = Date()
    /// Page state a shot pins instead of the page's own: the tab, the selected row, the ticks and the rows the Stop alert
    /// names (nil leaves the page's own).
    var tab: ActivityTable?
    var selection: String?
    var ticked: Set<String>?
    var stopAlertIDs: [String] = []
    /// The app that hosts a session, pinned for a shot (the real resolver finds none for a synthetic pid); nil leaves the
    /// page's own.
    var hostApp: (@Sendable (Int) -> HostApp?)?
}

/// The redesign's Activity page (RB-R7; the mock's `pageActivity`): the hero `1 waiting for you` (or the running count),
/// Sessions grouped by CLI with waiting first and Failures, each tab with its own inspector, Stop from the selected row or the
/// ticked ones, and Show Terminal in the inspector. Hands the frame its parts (`FramePageContent`); every part reads the
/// same `ActivityPageData`, so the hero, the rows, the header's Stop and the panel cannot disagree.
enum ActivityPage {
    @MainActor
    static func content(_ model: FrameModel, preview: ActivityPreview? = nil) -> FramePageContent {
        let state = ActivityPageState.of(model)
        if let hostApp = preview?.hostApp { state.hostApp = hostApp }
        let context = ActivityPageContext(model: model, state: state, preview: preview)
        return FramePageContent(
            filters: AnyView(ActivityFilterRow(context: context)),
            searchItems: context.data().searchItems,
            headerButton: AnyView(ActivityStopButton(context: context)),
            body: AnyView(ActivityPageBody(context: context)),
            inspector: AnyView(ActivityInspector(context: context)),
            overlayActions: AnyView(ActivityOverlayActions(context: context)))
    }
}

/// What every part of the page holds: the frame's model, the page state and an optional fixed reading.
struct ActivityPageContext {
    let model: FrameModel
    let state: ActivityPageState
    var preview: ActivityPreview?

    /// The page's derivation now. Reads the store (observed), the route and the page state.
    @MainActor
    func data(now: Date = Date()) -> ActivityPageData {
        guard let preview else { return ActivityPageData(state.input(model: model, now: now)) }
        return ActivityPageData(ActivityPageInput(
            clis: preview.clis, sessions: preview.sessions, sessionCLIs: preview.sessionCLIs, failures: preview.failures, hasReport: preview.hasReport,
            source: preview.source, figure: preview.figure, tab: preview.tab ?? state.tab, scope: state.scope, dismissed: state.dismissed,
            ticked: preview.ticked ?? state.ticked, selection: preview.selection ?? model.router.route.selection, now: preview.now,
            query: model.search.query))
    }

    /// The rows the Stop alert names: the page's, or the ones a shot pins.
    @MainActor
    func stopTargets(in data: ActivityPageData) -> [ActivitySessionRow] {
        guard let ids = preview?.stopAlertIDs, !ids.isEmpty else { return state.stopTargets }
        return data.sessionRows.filter { ids.contains($0.id) }
    }

    /// The row actions of a session (RD-R16: one list for the selected row's buttons, the context menu, the accessibility
    /// actions and the Item menu). A live session leads with Show Terminal (RD36), whose button is the inspector's, so the
    /// row draws none for it (`isMenuOnly`): with it a waiting session's menu holds more than the destructive Stop…, and
    /// ⇧⌘T brings its terminal forward as on Inbox. With no host app (tmux, screen, ssh) it is disabled and reads "Terminal
    /// app not found", as the inspector's button and Inbox's (RD36); the host is looked up once per report
    /// (`ActivityPageState.host`). Stop… asks first; S is its key (RD39).
    @MainActor
    func actions(for row: ActivitySessionRow, toasts: ToastCenter) -> [FrameRowAction] {
        let pending = model.writes.isPending(ActivityPageState.stopControl(row)) || model.writes.isPending(ActivityPageState.stopManyControl)
        var list: [FrameRowAction] = []
        if row.isLive {
            let hasHost = state.host(of: row) != nil
            list.append(FrameRowAction(id: "showTerminal", title: hasHost ? "Show Terminal" : ActivityPageState.noHost, shortcut: .showTerminal,
                                       isEnabled: hasHost, isMenuOnly: true) { state.showTerminal(row, toasts: toasts) })
        }
        list.append(FrameRowAction(id: "stop", title: "Stop…", shortcut: FrameShortcut("s", modifiers: []), isDestructive: true,
                                   isEnabled: row.canStop && !pending) { state.requestStop([row]) })
        return list
    }

    /// A failure's row actions: Copy Command on the selected row, and Dismiss, whose button is the inspector's (`isMenuOnly`:
    /// a context-menu item, an accessibility action and ⇧⌘D in the Item menu, RD-R16 Keyboard).
    @MainActor
    func actions(for row: ActivityFailureRow, toasts: ToastCenter) -> [FrameRowAction] {
        [FrameRowAction(id: "copyCommand", title: "Copy Command", shortcut: .copyCommand) {
            state.copyCommand(row, toasts: toasts)
        }, FrameRowAction(id: "dismiss", title: "Dismiss", shortcut: .dismiss, isMenuOnly: true) {
            state.dismiss(row, toasts: toasts, router: model.router)
        }]
    }
}

/// The filter row: the Sessions / Failures pills and the agent dropdown at the right edge.
private struct ActivityFilterRow: View {
    let context: ActivityPageContext

    var body: some View {
        @Bindable var state = context.state
        let clis = context.preview?.clis ?? context.model.store.world().clis
        let options = clis.map { CLIMenuEntries.Option(cli: CLIIdentity(id: $0.id, name: $0.name), isSupported: $0.supports.logs) }
        // A shot that pins the tab shows it in the pills too.
        let tab = context.preview?.tab ?? state.tab
        ForEach(ActivityTable.allCases) { table in
            FilterPill(table.title, isOn: tab == table) { state.show(table, router: context.model.router) }
        }
        Spacer(minLength: 0)
        DropdownPill(CLIMenuEntries.scopeTitle(options, scope: state.scope)) { state.isScopeMenuOpen.toggle() }
            .help("Choose the agents this page covers")
            .accessibilityLabel("Agents shown")
            .popover(isPresented: $state.isScopeMenuOpen, arrowEdge: .bottom) {
                MenuPanel(heading: CLIMenuEntries.scopeHeading, entries: CLIMenuEntries.scope(options, scope: state.scope),
                          pick: { id in state.setScope(id == CLIMenuEntries.allID ? nil : id) },
                          close: { state.isScopeMenuOpen = false })
            }
    }
}

/// The header's button: `Select`, disabled, while no session is ticked (the rows' boxes select); `Stop N…` once sessions are
/// ticked on the Sessions tab, the one red action (S109). It keeps its place on both tabs.
private struct ActivityStopButton: View {
    let context: ActivityPageContext

    var body: some View {
        let data = context.data()
        if let title = data.primaryTitle {
            CommandButton(title, icon: .stopCircle, size: .header, tone: .stop,
                          isLoading: context.model.writes.isPending(ActivityPageState.stopManyControl)) {
                context.state.requestStop(data.picks)
            }
            .help(data.primaryHelp ?? title)
            .accessibilityLabel(data.primaryHelp ?? title)
        } else {
            CommandButton(FrameHeaderButton.selectTitle, icon: .listChecks, size: .header) {}
                .disabled(true)
                .help(FrameHeaderButton.selectHelp)
        }
    }
}

/// The selected row's actions at the overlay inspector's top below 1100 pt (DS-R10 Inspector).
private struct ActivityOverlayActions: View {
    let context: ActivityPageContext
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        let data = context.data()
        if let row = data.selectedSession {
            FrameRowActionButtons(actions: context.actions(for: row, toasts: toasts))
        } else if let row = data.selectedFailure {
            FrameRowActionButtons(actions: context.actions(for: row, toasts: toasts))
        }
    }
}

/// The list column: hero, the state band, then the tab's table or its empty state.
private struct ActivityPageBody: View {
    let context: ActivityPageContext
    @Environment(FrameChrome.self) private var chrome
    @Environment(\.materialLook) private var look

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            let data = context.data(now: context.preview?.now ?? timeline.date)
            SpaceVibeScrollView {
                VStack(alignment: .leading, spacing: SpaceRole.step16) {
                    // The mock's `.hdr` (4 above, 8 beside, 20 below with the stack's 16), as on every page (RB-F4).
                    PageHero(data.hero.figure, label: data.hero.label)
                        .padding(.top, SpaceRole.step4)
                        .padding(.horizontal, SpaceRole.step8)
                        .padding(.bottom, SpaceRole.step4)
                    content(data)
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .frameListKeys(rows: data.visibleIDs, router: context.model.router, chrome: chrome)
            // Space ticks the selected session, as on Inbox and Clean; Failures has no checkboxes (RD40).
            .onKeyPress(.space) {
                guard let id = data.spaceTicks(context.model.router.route.selection) else { return .ignored }
                context.state.toggleTick(id)
                return .handled
            }
            // RD44: the first shown row is selected on opening and whenever the tab, the CLI menu or the search hides the
            // selected one (`FrameRouter.keepSelection`, the rule `frameFirstRowSelection` applies). Only once a reading is
            // shown: before the first report the session the glance widget opened (`FrameRoute.session`) must survive. A shot
            // pins its own selection instead.
            .onChange(of: ActivityFirstRowInput(route: context.model.router.route, rows: data.visibleIDs, isReady: !data.isReading),
                      initial: true) { _, input in
                guard context.preview == nil, input.isReady else { return }
                context.model.router.keepSelection(onPage: .activity, among: input.rows)
            }
            .stopAlert(isPresented: Binding(get: { !context.stopTargets(in: data).isEmpty }, set: { if !$0 { context.state.cancelStop() } }),
                       text: ActivityPageData.stopText(context.stopTargets(in: data))) {
                context.state.confirmStop(writes: context.model.writes)
            }
        }
        .onDisappear { context.state.pageLeft() }
    }

    @ViewBuilder
    private func content(_ data: ActivityPageData) -> some View {
        switch data.phase {
        case .reading:
            StatusBanner(.scanning(progress: nil), title: "Reading the process table and session logs…")
            RowGroup { SkeletonRows(count: 4) }
        case .unreadable(let reason):
            problem(title: "Sessions could not be read", detail: reason)
        case .ready(let stale):
            if let stale { problem(title: "Showing the last reading", detail: stale) }
            if data.isSearchMiss {
                FrameSearchNoMatch(items: data.searchItems, search: context.model.search)
            } else {
                switch data.input.tab {
                case .sessions:
                    ActivitySessionsList(context: context, data: data, isWide: isWide)
                case .failures:
                    ActivityFailuresList(context: context, data: data)
                }
            }
        }
    }

    /// The mock's `ctx.wide`: the main column (the window less the sidebar and a docked inspector, `FrameChrome.listWidth`, the
    /// mock's `mw`) is at least 940, measured outside the content's safe-area padding. A shot without a window width is wide.
    private var isWide: Bool {
        let width = chrome.listWidth(hasInspector: FramePage.activity.hasInspector)
        return chrome.windowWidth == 0 || width >= TableColumnWidth.wideListWidth
    }

    /// The error band (RD-R13): what could not be read, the core's sentence, and Try Again, which reads again at once.
    private func problem(title: String, detail: String) -> some View {
        StatusBanner(.problem(.attention), title: title, detail: detail) {
            Button("Try Again") { Task { await context.model.store.refresh(force: true) } }
                .buttonStyle(PushButtonStyle(.control, size: .small))
                .focusEffectDisabled()
        }
    }
}

/// What Activity's first-row rule watches (RD44): a change in any of these may leave the page without a selected row it shows.
private struct ActivityFirstRowInput: Equatable {
    let route: FrameRoute
    let rows: [String]
    let isReady: Bool
}
