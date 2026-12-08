import AppKit
import Foundation
import Observation

/// A removal that names its readers before it writes (RD-R11 "every other removal path … Clean names the readers too"):
/// the confirmation's lines and the request it runs.
struct CleanConfirmation {
    let items: [RemoveConfirmation.Item]
    let request: CleanRequest
    /// `FrameRouter.revision` when it opened: a route changed from outside since (the glance widget) closes it.
    var routeRevision = 0
}

/// Clean's own view state (AR3: never in the store): select mode and its ticks, whether the panel was closed, the log age
/// menu, the removal waiting for its confirmation and the move's progress and Cancel. Nothing is ticked at first (RD41). The
/// log age is a fact of the store (`FrameFacts.cleanLogAges`), because what can be cleaned, which the sidebar shows, depends
/// on it. One per `FrameModel` (`FrameModel.pageState`).
@MainActor
@Observable
final class CleanPageState {
    var ticked: Set<String> = []
    /// Select mode (mock `clean-select`): the rows carry checkboxes and the panel is the review.
    var isSelecting = false
    /// The panel's × was pressed: nothing is selected and no panel shows until a row is picked (as Skills, mock D14 O2).
    var isPanelClosed = false
    var isAgeMenuOpen = false
    var confirming: CleanConfirmation?
    let run = CleanMoveRun()

    static func of(_ model: FrameModel) -> CleanPageState {
        model.pageState(CleanPageState.self) { CleanPageState() }
    }

    func toggle(_ id: String) {
        if ticked.contains(id) { ticked.remove(id) } else { ticked.insert(id) }
    }

    /// Select mode on or off; leaving it drops every tick.
    func setSelecting(_ on: Bool) {
        isSelecting = on
        if !on { ticked = [] }
    }

    /// A tick on a row that can no longer hold one (it became locked, read-only or went) is dropped, never kept for when the
    /// lock ends: the next press takes only what the user sees ticked now.
    func keepTicks(_ tickable: Set<String>) {
        let kept = ticked.intersection(tickable)
        if kept != ticked { ticked = kept }
    }
}

/// Every press on Clean, through the one write path (AR4) or the store's on-demand read.
@MainActor
struct CleanActions {
    let model: FrameModel
    let state: CleanPageState
    let page: CleanPage
    let world: FrameWorld
    /// The window's toast center, for the notice after Scan Again. Views set it from the environment (`using(_:)`).
    var toasts: ToastCenter?

    var writes: FrameWrites { model.writes }

    func using(_ toasts: ToastCenter) -> CleanActions {
        var copy = self
        copy.toasts = toasts
        return copy
    }

    var isWriting: Bool { writes.isPending(FrameWrite.cleanControl) }

    /// A row pressed: in select mode it ticks an open row; otherwise it is selected and the panel shows it.
    func press(_ row: CleanRowModel) {
        if page.isSelecting {
            if row.isOpen { state.toggle(row.id) }
        } else {
            select(row.id)
        }
    }

    func select(_ id: String?) {
        if id != nil { state.isPanelClosed = false }
        model.router.select(id)
    }

    /// The panel's ×: nothing selected, no panel, until a row is picked again.
    func closePanel() {
        state.isPanelClosed = true
        model.router.select(nil)
    }

    /// Space on the selected row in select mode: ticks it when open.
    func toggleFocused(_ id: String?) -> Bool {
        guard page.isSelecting, let row = page.row(id), row.isOpen else { return false }
        state.toggle(row.id)
        return true
    }

    /// The header's Select / Done (mock S32, S47).
    func toggleSelecting() { state.setSelecting(!state.isSelecting) }

    /// The list card's log age (mock C3): a fact of the store, for every CLI, so the hero and the sidebar follow it.
    func setAge(_ days: Int) {
        for cli in world.clis.map(\.id) { model.store.facts.cleanLogAges[cli] = days }
        state.isAgeMenuOpen = false
    }

    /// The page opened: `clean.scan` once (never on the frame's timer). Nothing while a move runs: its re-read follows it.
    func measure() async {
        guard !state.run.isRunning else { return }
        await model.store.readClean()
    }

    /// Scan Again: the same read, and "Measured again" once it answered.
    func scanAgain() {
        Task {
            // The answer of the scan this press waited for (it joins one in flight), never a later one's state.
            if await model.store.readClean() { toasts?.show("Measured again") }
        }
    }

    /// Try Again on a failure: every source and one scan (`refresh(force:)` runs the scan with the rest).
    func tryAgain() {
        Task { await model.store.refresh(force: true) }
    }

    /// The review's button: the ticked rows. Returns the write's task (tests wait on it).
    @discardableResult
    func remove() -> Task<Bool, Never>? { clean(ids: nil) }

    /// The panel's button: that one row, whatever is ticked.
    @discardableResult
    func clean(row: CleanRowModel) -> Task<Bool, Never>? {
        guard row.isOpen else { return nil }
        return clean(ids: [row.id])
    }

    /// At once with Undo when no picked file is shared; otherwise the confirmation names every reader first.
    private func clean(ids: [String]?) -> Task<Bool, Never>? {
        let request = page.request(world, ids: ids)
        guard !request.isEmpty, !isWriting else { return nil }
        guard page.sharedRows(world, ids: ids).isEmpty else {
            state.confirming = CleanConfirmation(items: page.confirmationItems(world, ids: ids), request: request,
                                                 routeRevision: model.router.revision)
            return nil
        }
        return start(request)
    }

    /// The confirmation's Remove: the write is pending before this returns (`FrameWrites.start`), and the dialog closes at
    /// once, so the review's progress and Cancel are in reach while the files move (the dialog would cover them).
    @discardableResult
    func confirm() -> Task<Bool, Never>? {
        guard let confirmation = state.confirming, let task = start(confirmation.request) else { return nil }
        state.confirming = nil
        return task
    }

    /// Cancel, and Esc through the frame (`FrameDialog.cancel`). The dialog closes as the write starts, so it never waits for
    /// one; the guard is for a write started elsewhere while it shows.
    func cancelConfirmation() {
        guard !isConfirming else { return }
        state.confirming = nil
    }

    var isConfirming: Bool { state.confirming != nil && isWriting }

    /// Cancel while files move: the move stops before its next file.
    func cancelMove() { state.run.cancel() }

    /// The review's Cancel: stops a running move, else leaves select mode.
    func cancelReview() {
        if state.run.isRunning { cancelMove() } else { state.setSelecting(false) }
    }

    /// "In Use by 1 Session": Activity, with that session selected when one holds the lock.
    func openActivity(_ row: CleanRowModel) {
        guard case .locked(let lock) = row.hold, let cli = row.agents.first?.id else { return }
        if lock.sessionIDs.count == 1, let id = lock.sessionIDs.first {
            model.router.go(to: .session("\(cli):\(id)"))
        } else {
            model.router.go(to: FrameRoute(page: .activity))
        }
    }

    func reveal(_ path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: (path as NSString).expandingTildeInPath)])
    }

    /// Clean's write, pending at once. The ticks it took are dropped as soon as the core answered (before the re-read), so
    /// the button is never drawn enabled for rows that already moved.
    private func start(_ request: CleanRequest) -> Task<Bool, Never>? {
        let ids = request.rows.map(\.id) + request.logs.map { CleanPlan.LogRow.id($0.cli) } + request.caches
        let state = state
        let write = FrameWrite.clean(request, run: state.run, registry: world.snapshot.registry) { state.ticked.subtract(ids) }
        return writes.start(write)
    }
}
