import SwiftUI

/// A fixed reading for the Activity page instead of the store's (a state shot): everything `ActivityPageInput` takes from the
/// store and the clock, and the page state a shot pins instead of the page's own (nil leaves the page's own).
struct ActivityPreview: Sendable {
    var clis: [CoreRegistryCLI]
    var sessions: [CoreActivitySession]
    var failures: [CoreActivityFailure]
    var hasReport = true
    var source: FrameSourceState? = .ready
    var figure: PageFigure
    var now = Date()
    var tab: ActivityTable?
    var selection: String?
    var isSelecting = false
    var ticked: Set<String>?
    /// The rows that read Stopping, as while the core answers their Stop.
    var stopping: Set<String> = []
    /// The rows the Stop confirmation names.
    var stopAlertIDs: [String] = []
    /// The row whose context menu is open (`overlay-context`), at `contextMenuPoint` in the row.
    var contextMenuID: String?
    /// The app that hosts a session, pinned for a shot (the real resolver finds none for a synthetic pid).
    var hostApp: (@Sendable (Int) -> HostApp?)?
}

extension ActivityPreview {
    /// Where the mock's `overlay-context` opens the menu in the row: 167 from its leading edge, 45 down (`left:452px;top:392px`
    /// over the row at 285, 347).
    static let contextMenuPoint = CGPoint(x: 167, y: 45)
}

/// The Activity page of the dark mock (PT-R4; `src/pages/activity.mjs`): the hero row (Waiting for you or Running, then the
/// hero's complement, Live sessions and Failures), the list card with the Sessions and Failures pills in its head and the rows
/// grouped by agent, and the right panel of the selected session or failed command with Show Terminal and Stop… (the one red
/// action, S109). Stop asks first (`ActivityStopDialog`) and goes through `FrameWrites` only (S-R6). Every part reads the
/// same `ActivityPageData`, so the hero, the rows and the panel cannot disagree.
enum ActivityPage {
    @MainActor
    static func content(_ model: FrameModel, preview: ActivityPreview? = nil) -> FramePageContent {
        let state = ActivityPageState.of(model)
        if let hostApp = preview?.hostApp { state.hostApp = hostApp }
        let context = ActivityPageContext(model: model, state: state, preview: preview)
        let data = context.data()
        let failed: Bool = if case .unreadable = data.phase { true } else { false }
        let targets = context.stopTargets(in: data)
        let dialogOpen = !targets.isEmpty && (preview != nil || state.stopRevision == model.router.revision)
        return FramePageContent(
            // The read failed with nothing to show: the failed card alone (mock S74).
            hero: failed ? nil : AnyView(ActivityHeroRow(context: context)),
            searchItems: failed ? nil : data.searchItems,
            headerButton: AnyView(ActivitySelectButton(context: context)),
            body: AnyView(ActivityListCard(context: context)),
            inspector: failed ? nil : AnyView(ActivityPanel(context: context)),
            ownsPanel: true,
            // As `ActivityPanel` decides: one session or failure, or the select review.
            panelIsIdle: data.isReading || !((data.input.isSelecting && data.input.tab == .sessions)
                || data.selectedSession != nil || data.selectedFailure != nil),
            dialog: dialogOpen ? FrameDialog(id: "activity.stop", cancel: { state.cancelStop() }) {
                ActivityStopDialog(context: context, targets: targets)
            } : nil)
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
            clis: preview.clis, sessions: preview.sessions, failures: preview.failures, hasReport: preview.hasReport,
            source: preview.source, figure: preview.figure, tab: preview.tab ?? state.tab, dismissed: state.dismissed,
            ticked: preview.ticked ?? state.ticked, isSelecting: preview.isSelecting || state.isSelecting,
            stopping: preview.stopping.union(state.stopping), selection: preview.selection ?? model.router.route.selection,
            now: preview.now, query: model.search.query))
    }

    /// The rows the Stop confirmation names: the page's, or the ones a shot pins.
    @MainActor
    func stopTargets(in data: ActivityPageData) -> [ActivitySessionRow] {
        guard let ids = preview?.stopAlertIDs, !ids.isEmpty else { return state.stopTargets }
        return data.sessionRows.filter { ids.contains($0.id) }
    }

    /// A row picked by the pointer: selected, the panel open again.
    @MainActor
    func select(_ id: String, chrome: FrameChrome) {
        state.isPanelClosed = false
        model.router.select(id)
        chrome.pointerSelected()
        chrome.openInspector()
    }

    /// The panel's ×: nothing selected and no panel until a row is picked again (as Inbox).
    @MainActor
    func closePanel(chrome: FrameChrome) {
        state.isPanelClosed = true
        model.router.select(nil)
        _ = chrome.closeOverlays()
    }

    @MainActor
    func requestStop(_ rows: [ActivitySessionRow]) {
        state.requestStop(rows, revision: model.router.revision)
    }

    /// The row actions of a session (RD-R16: one list for the context menu, the accessibility actions and the Item menu; the
    /// buttons are the panel's). A live session leads with Show Terminal (RD36): with no host app (tmux, screen, ssh) it is
    /// disabled and reads "Terminal app not found"; the host is looked up once per report (`ActivityPageState.host`).
    /// Stop… asks first; S is its key (RD39). Off for an ended row, one the core cannot name again, while its Stop runs and
    /// while the reading is stale (notshown.md).
    @MainActor
    func actions(for row: ActivitySessionRow, toasts: ToastCenter) -> [FrameRowAction] {
        let data = data()
        let pending = model.writes.isPending(ActivityPageState.stopControl(row)) || model.writes.isPending(ActivityPageState.stopManyControl)
        var list: [FrameRowAction] = []
        if row.isLive {
            let hasHost = state.host(of: row) != nil
            list.append(FrameRowAction(id: "showTerminal", title: hasHost ? "Show Terminal" : ActivityPageState.noHost, shortcut: .showTerminal,
                                       isEnabled: hasHost, isMenuOnly: true) { state.showTerminal(row, toasts: toasts) })
        }
        list.append(FrameRowAction(id: "stop", title: "Stop…", shortcut: FrameShortcut("s", modifiers: []), isDestructive: true,
                                   isEnabled: data.canStop(row) && !pending, isMenuOnly: true) { requestStop([row]) })
        list.append(FrameRowAction(id: "copyID", title: "Copy Session ID", isMenuOnly: true) { state.copySessionID(row, toasts: toasts) })
        return list
    }

    /// A failure's row actions: Copy Command and Dismiss, whose buttons are the panel's (a context-menu item, an
    /// accessibility action and ⇧⌘C / ⇧⌘D in the Item menu, RD-R16 Keyboard).
    @MainActor
    func actions(for row: ActivityFailureRow, toasts: ToastCenter) -> [FrameRowAction] {
        [FrameRowAction(id: "copyCommand", title: "Copy Command", shortcut: .copyCommand, isMenuOnly: true) {
            state.copyCommand(row, toasts: toasts)
        }, FrameRowAction(id: "dismiss", title: "Dismiss", shortcut: .dismiss, isMenuOnly: true) {
            state.dismiss(row, toasts: toasts, router: model.router)
        }]
    }
}

/// Redraws `content` with the page's data every minute (the ages move on) and at once on a store change.
struct ActivityLive<Content: View>: View {
    let context: ActivityPageContext
    @ViewBuilder let content: (ActivityPageData) -> Content

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            content(context.data(now: context.preview?.now ?? timeline.date))
        }
    }
}

/// The hero row (`top(set)`): the hero, then the three tiles; the hero alone while nothing runs (`activity-empty`).
private struct ActivityHeroRow: View {
    let context: ActivityPageContext
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        ActivityLive(context: context) { data in
            let short = chrome.windowHeight > 0 && chrome.windowHeight < FrameRole.compactBelowHeight
            let compact = chrome.windowWidth < FrameRole.compactBelowWidth
            let tiles = data.tiles
            HeroTileRow(form: .at(windowWidth: chrome.windowWidth)) {
                if let hero = data.hero {
                    HeroFigureTile(value: hero.value, label: hero.label, unit: hero.unit, sub: hero.sub, tone: hero.tone, short: short)
                }
            } first: {
                tile(tiles, 0, compact: compact, short: short)
            } second: {
                tile(tiles, 1, compact: compact, short: short)
            } third: {
                tile(tiles, 2, compact: compact, short: short)
            }
        }
    }

    @ViewBuilder
    private func tile(_ tiles: [ActivityTile], _ index: Int, compact: Bool, short: Bool) -> some View {
        if tiles.indices.contains(index) {
            let tile = tiles[index]
            StatFigureTile(icon: tile.icon, label: tile.label, value: tile.value, unit: tile.unit, sub: tile.sub,
                           compactSides: compact, hidesSub: short)
        }
    }
}

/// The header's button (mock S47): Select, Done in select mode (notshown.md); disabled on Failures and while no session can
/// be ticked.
private struct ActivitySelectButton: View {
    let context: ActivityPageContext

    var body: some View {
        let data = context.data()
        CommandButton(data.selectTitle, icon: .listChecks, size: .header) { context.state.toggleSelecting() }
            .disabled(!data.canSelect)
            .help(data.input.tab == .failures ? "Select works on Sessions" : data.canSelect ? "Tick sessions to stop them together"
                : "No session can be stopped")
    }
}

/// The Stop confirmation (`overlay-stop`, GLOSSARY Stop: the one write with no Undo names its target and consequence
/// first): one session names its agent, project, state and age and the pid it signals; several list up to 5 and "and N
/// more". Cancel is the default (Return); Stop Session is the red action and never the default (RD-R16).
struct ActivityStopDialog: View {
    let context: ActivityPageContext
    let targets: [ActivitySessionRow]

    var body: some View {
        let text = ActivityPageData.stopText(targets)
        ConfirmCardOverlay(cancel: { context.state.cancelStop() }) {
            if targets.count == 1, let row = targets.first {
                ConfirmCard(title: text.title, target: .init(name: row.cliName, lead: row.project, detail: Self.detail(row)), consequence: Self.consequence(row),
                            emphasis: String(row.session.pid), note: Self.note) {
                    AgentLogoTile(row.cliName, glyph: EquipFrame.glyph(CLIIdentity(id: row.cliID, name: row.cliName)))
                } buttons: { buttons(text) }
            } else {
                ConfirmCard(title: text.title, consequence: (text.lines + [StopAlertText.consequence]).joined(separator: "\n"),
                            note: Self.note) { buttons(text) }
            }
        }
    }

    @ViewBuilder
    private func buttons(_ text: StopAlertText) -> some View {
        CommandButton("Cancel") { context.state.cancelStop() }
            .keyboardShortcut(.defaultAction)
        CommandButton(targets.count == 1 ? "Stop Session" : text.confirmTitle, icon: .square, tone: .stop) {
            context.state.confirmStop(writes: context.model.writes)
        }
    }

    /// The target block's detail after the project: "running 14 min".
    static func detail(_ row: ActivitySessionRow) -> String {
        let age = row.ageMs.map { " \(ActivityFormat.span($0))" } ?? ""
        return "\(row.stateWord.lowercased())\(age)"
    }

    static func consequence(_ row: ActivitySessionRow) -> String {
        "Sends SIGTERM to pid \(row.session.pid). Unsaved work in that session may be lost. This cannot be undone."
    }

    static let note = "SpaceVibe checks that the pid still belongs to this session before it sends anything."
}
