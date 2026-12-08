import SwiftUI

/// What a region hands the frame for its page: the list, the right panel, the header's button, the filter row and what its
/// search finds. The frame owns where each goes (the window skeleton, PT-R3: header, filter row, list and panel); a region
/// owns what is in it. A page without a panel leaves `inspector` nil.
struct FramePageContent {
    /// The filter row under the header (`system.md` section 2 "Filter row"): the page's filter pills, then a spacer and the
    /// dropdown pill at the right. The frame places the row; the page draws its pills.
    var filters: AnyView?
    /// The hero row under the header (`system.md` section 2 "Hero row": the hero tile and three stat tiles, mock D45, S79),
    /// 24 below the header; the filter row then sits 16 below it and the split 12 below the filters (D47).
    var hero: AnyView?
    /// What the page's search finds, plural ("skills"): the frame draws the header search with "Search <items>" and ⌘F
    /// focuses it; the page filters its list by `FrameModel.search`. Nil: no search on the page.
    var searchItems: String?
    /// The header's one button (`head(…, btn(…))`, a 40 pt `CommandButton`), at the right of the search field.
    var headerButton: AnyView?
    var body: AnyView
    var inspector: AnyView?
    /// The page draws its whole right panel (`RightPanel` with its sections and action group) instead of handing one
    /// section the frame wraps: the frame places it as given beside the list, and in the sheet below 1100 pt without the
    /// frame's close row (the panel has its own ×), with `isPanelSheet` set.
    var ownsPanel = false
    /// The panel shows no one item and no removal review (the idle task lists, a pending or empty panel, the Agents pins):
    /// below 1100 pt it has no sheet, which shows only while the panel holds an item or the review (mock S96).
    var panelIsIdle = false
    /// The selected row's actions, repeated at the top of the panel sheet below 1100 pt, where the sheet covers the row
    /// (mock S96).
    var overlayActions: AnyView?
    /// The sheet or confirmation open on the page, drawn by the frame over the whole window (RD-R16 Dialogs).
    var dialog: FrameDialog?

    /// A region that is not built yet (plan, FE-P9 shape): "Not built yet" on the list, and on a page that has a panel the
    /// panel's empty state.
    static func notBuilt(_ page: FramePage) -> FramePageContent {
        FramePageContent(
            body: AnyView(PageEmptyState(icon: page.icon, title: "Not built yet",
                                         text: "\(page.title) has no view in the redesign yet.")),
            inspector: page.hasInspector
                ? AnyView(PageEmptyState(icon: .sidebarSimple, text: "Select a row to see its details."))
                : nil)
    }
}

/// The words every page's header button shares (`btn('listChecks', 'Select')`, mock S47: search and Select on every page).
enum FrameHeaderButton {
    /// Before any row is ticked. Disabled: the rows' boxes do the selecting until the pages get the mock's select mode.
    static let selectTitle = "Select"
    static let doneTitle = "Done"
    static let selectHelp = "Tick rows to select them"
    static let reviewHelp = "Open the review of the ticked rows"

    /// What a press of the select-mode button does.
    enum Press: Equatable, Sendable {
        /// Select mode on or off.
        case toggle
        /// Opens the panel sheet that holds the review: below 1100 pt a row click only ticks, so this is the visible way to it.
        case review
    }

    /// Below `FrameRole.sheetBelowWidth`, in select mode with at least one shown row ticked, the button opens the review;
    /// otherwise it toggles select mode. `ticked` counts only ticked rows the search shows.
    static func press(isSelecting: Bool, ticked: Int, windowWidth: CGFloat) -> Press {
        isSelecting && ticked > 0 && FrameInspectorState.isSheetWidth(windowWidth) ? .review : .toggle
    }

    /// `Select`; `Done` in select mode; `Review N` where the press opens the review.
    static func title(isSelecting: Bool, ticked: Int, windowWidth: CGFloat) -> String {
        guard isSelecting else { return selectTitle }
        return press(isSelecting: true, ticked: ticked, windowWidth: windowWidth) == .review
            ? "Review \(NumberWording.count(ticked))" : doneTitle
    }
}

/// The select-mode button of a page's header (Clean, Skills, Subagents, Hooks; mock S32, S47): `Select`, `Done`, and below
/// 1100 pt with rows ticked `Review N`, which opens the sheet holding the review (`FrameChrome.pressSelectButton`). The way
/// out of select mode there is the review's Cancel, or unticking every row, which brings `Done` back.
struct FrameSelectButton: View {
    @Environment(FrameChrome.self) private var chrome
    let isSelecting: Bool
    /// The ticked rows the search shows.
    let ticked: Int
    /// Select mode cannot be turned on or off now. `Review N` stays enabled: a running write's progress and Cancel are in
    /// the review.
    let isDisabled: Bool
    /// The help outside select mode.
    let selectHelp: String
    let toggle: () -> Void

    var body: some View {
        let press = FrameHeaderButton.press(isSelecting: isSelecting, ticked: ticked, windowWidth: chrome.windowWidth)
        CommandButton(FrameHeaderButton.title(isSelecting: isSelecting, ticked: ticked, windowWidth: chrome.windowWidth),
                      icon: press == .review ? .listChecks : isSelecting ? .check : .listChecks, size: .header) {
            chrome.pressSelectButton(isSelecting: isSelecting, ticked: ticked, toggle: toggle)
        }
        .disabled(press == .toggle && isDisabled)
        .help(press == .review ? FrameHeaderButton.reviewHelp : isSelecting ? "Leave select mode" : selectHelp)
    }
}

/// A sheet or a confirmation a page has open (RD-R16 Dialogs; the mock's `.scrim`): the frame draws it above the sidebar,
/// the toolbar, the list and the inspector, so its scrim covers the whole window, as the mock draws it. While it is open the
/// frame hides everything below it from VoiceOver and the keyboard, moves the focus into it and gives the focus back where it
/// was when it closes; Esc cancels it before any other overlay (`FrameEscape`), and the menu bar's page, inspector, refresh,
/// Undo and Item commands wait (`FrameCommandTarget.isModal`). The content is a `DialogSheet`, whose Cancel is the default
/// button (Return); `id` tells one dialog from the next, so the focus moves in again when another one replaces it.
struct FrameDialog {
    let id: String
    let content: AnyView
    /// Esc: the dialog's Cancel. The dialog itself ignores it while its write runs.
    let cancel: @MainActor () -> Void

    init<Content: View>(id: String, cancel: @escaping @MainActor () -> Void, @ViewBuilder content: () -> Content) {
        self.id = id
        self.cancel = cancel
        self.content = AnyView(content())
    }
}

/// What Esc closes in the frame, first match wins: the open dialog, then the panel sheet. Pure.
enum FrameEscape: Equatable, Sendable {
    case dialog, overlays, nothing

    static func target(hasDialog: Bool, presentation: InspectorPresentation) -> FrameEscape {
        if hasDialog { return .dialog }
        return presentation == .sheet ? .overlays : .nothing
    }
}

/// The page's figure as its sidebar item shows it (the mock's nav counts): the same `PageFigure` the hero reads, so the two
/// cannot disagree (AR3). Neutral text (D39 4); Activity adds the amber dot while a session waits for the owner, and a page
/// whose source is still reading shows the 5 pt pending dot instead of a value.
struct FrameSidebarValue: Equatable, Sendable {
    /// The figure, as the hero shows it ("14", "780 MB", "77% left").
    var text: String?
    /// Activity and Agents: the word after the figure ("waiting", "running", "tracked"), so the item reads "1 waiting" or
    /// "2 tracked" as the mock words it.
    var unit: String?
    /// Activity only: a session waits for the owner (the amber dot).
    var isWaiting = false
    var isPending = false
    /// Inbox only: the findings that are critical, for "N need you, M critical" (RD-R16).
    var criticalCount = 0

    static let none = FrameSidebarValue()
    static let pending = FrameSidebarValue(isPending: true)

    init(text: String? = nil, unit: String? = nil, isWaiting: Bool = false, isPending: Bool = false, criticalCount: Int = 0) {
        self.text = text
        self.unit = unit
        self.isWaiting = isWaiting
        self.isPending = isPending
        self.criticalCount = criticalCount
    }

    init(figure: PageFigure, page: FramePage, criticalCount: Int = 0) {
        switch figure {
        case .pending: self = .pending
        case .failed, .unmeasurable: self.init(text: "Unmeasurable")
        case .notMeasured: self.init()
        case .count(let n, let tone) where page == .activity:
            // The Activity figure is the waiting count while a session waits (tone attention), else the running count.
            let waiting = tone != nil
            self.init(text: NumberWording.count(n), unit: waiting ? "waiting" : "running", isWaiting: waiting && n > 0)
        // Agents: "6 tracked", as the mock's nav words it.
        case .count(let n, _) where page == .agents: self.init(text: NumberWording.count(n), unit: "tracked")
        case .count(let n, _): self.init(text: NumberWording.count(n), criticalCount: criticalCount)
        case .percentLeft(_, _, isOver: true): self.init(text: Self.overLimit)
        case .percentLeft(let left, _, _): self.init(text: "\(WindowPace.percentText(left)) left")
        // Clean's figure in MB only, as its hero draws it (mock D47).
        case .bytes(let bytes): self.init(text: NumberWording.megabytes(bytes))
        }
    }

    /// The Limits value while the Window that needs you is over its limit (RD54).
    static let overLimit = "Over limit"

    /// What the nav item draws at its right end.
    var trailing: SidebarNavTrailing {
        if isPending { return .pending }
        guard let text else { return .none }
        let shown = unit.map { "\(text) \($0)" } ?? text
        return isWaiting ? .waiting(shown) : .count(shown)
    }

    /// What VoiceOver reads for the item: "Inbox, 11 need you, 2 critical"; "Skills, 4" elsewhere; "Skills, reading" while
    /// pending; the title alone without a value.
    func spokenLabel(for page: FramePage) -> String {
        if isPending { return "\(page.title), reading" }
        guard let text else { return page.title }
        let shown = unit.map { "\(text) \($0)" } ?? text
        guard page == .inbox, text != "Unmeasurable" else { return "\(page.title), \(shown)" }
        let critical = criticalCount > 0 ? ", \(NumberWording.count(criticalCount)) critical" : ""
        return "\(page.title), \(text) need you\(critical)"
    }
}

/// Every page's sidebar value. `none` draws the items without values (a shot, a specimen).
struct FrameSidebarValues: Equatable, Sendable {
    var values: [FramePage: FrameSidebarValue] = [:]

    static let none = FrameSidebarValues()

    subscript(page: FramePage) -> FrameSidebarValue { values[page] ?? .none }

    /// From the store: `FrameWorld.figure(for:)` per page, with the store's loading and failed sources.
    @MainActor
    static func from(_ store: FrameStore, now: Date = Date()) -> FrameSidebarValues {
        let world = store.world(now: now)
        let loading = store.loading, failed = store.failedEmpty
        let critical = world.findings.filter { $0.severity == .critical }.count
        var values: [FramePage: FrameSidebarValue] = [:]
        for page in FramePage.allCases {
            let figure = world.figure(for: page, loading: loading, failed: failed)
            values[page] = FrameSidebarValue(figure: figure, page: page, criticalCount: page == .inbox ? critical : 0)
        }
        return FrameSidebarValues(values: values)
    }
}

/// The sidebar footer's data (`system.md` section 2 "Sidebar footer"), only what the shell has: the usage scan's state for the
/// status row, and the registry, Settings › CLIs and the readers map for the workspace card. The mock's "last 24 days" is not
/// drawn: the shell does not know the span of the logs the scan read.
struct FrameSidebarFooter: Equatable, Sendable {
    /// The status row: nil before `loadout.rows` first answered.
    enum Usage: Equatable, Sendable { case reading, read, unreadable }

    struct Agent: Equatable, Sendable {
        let id: String
        let name: String
    }

    var usage: Usage?
    /// The shown CLIs, registry order: the card's strip and its "tracked" count.
    var tracked: [Agent] = []
    /// Settings › CLIs' Balance pins.
    var pinned = 0
    /// The CLIs that own a Skills or Subagents folder on this Mac (`CLIPreferences.installedForBalance`); nil before the
    /// readers map was read.
    var found: Int?

    static let none = FrameSidebarFooter()

    /// The status row's words and whether its green dot shows.
    var usageLine: (text: String, isLive: Bool)? {
        switch usage {
        case .reading: ("Usage · reading logs", false)
        case .read: ("Usage · logs read", true)
        case .unreadable: ("Usage · logs unreadable", false)
        case nil: nil
        }
    }

    /// The workspace card shows only once every number it says is known.
    var hasWorkspace: Bool { !tracked.isEmpty && found != nil }

    @MainActor
    static func from(_ store: FrameStore, now: Date = Date()) -> FrameSidebarFooter {
        let world = store.world(now: now)
        let usage: Usage? = if store.failedEmpty.contains(.loadout) {
            .unreadable
        } else if let loadout = store.snapshot.loadout {
            loadout.usage == .scanning ? .reading : .read
        } else {
            store.loading.contains(.loadout) ? .reading : nil
        }
        return FrameSidebarFooter(usage: usage, tracked: world.clis.map { Agent(id: $0.id, name: $0.name) },
                                  pinned: world.facts.findings.pinned.count,
                                  found: CLIPreferences.installedForBalance(store.snapshot.loadout?.folders)?.count)
    }
}
