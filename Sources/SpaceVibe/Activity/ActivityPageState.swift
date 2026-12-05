import AppKit
import Foundation
import Observation

/// The Activity page's own view state and its actions (plan AR3: page state never lives in the store). The tab, select
/// mode and its ticks, the dismissed failures, the open Stop confirmation, the sessions whose Stop runs, whether the panel
/// was closed, and when the latest report arrived. Writes
/// go through `FrameWrites` only (AR4); the one write here is Stop, through `FrameWrite.stop`, which calls `activity.stop`
/// (S-R6: only `activity.Stop` signals a process). Stop has no Undo; the page confirms first (RD-R16).
///
/// One instance lives as long as the frame's `FrameModel` (`ActivityPageState.of(_:)`), so the tab and the dismissals survive
/// a visit to another page, as v5's dismissals last the session (G13); ticks, select mode and the confirmation do not.
@MainActor
@Observable
final class ActivityPageState {
    var tab: ActivityTable = .sessions
    /// Select mode on Sessions (notshown.md): checkboxes on the stoppable rows, the panel reviews the ticked ones.
    private(set) var isSelecting = false
    private(set) var ticked: Set<String> = []
    /// The panel's × was pressed: nothing is selected and no panel shows until a row is picked; the first-row rule (RD44)
    /// waits meanwhile, as on Inbox.
    var isPanelClosed = false
    /// The rows whose confirmed Stop the core is answering: they read Stopping until it answered.
    private(set) var stopping: Set<String> = []
    /// Failures the user dismissed, by `ActivityFailureItem.dismissKey`: a dismissal holds until the same failure fails again.
    private(set) var dismissed: Set<String> = []
    /// The sessions the open Stop confirmation names; empty when it is closed.
    private(set) var stopTargets: [ActivitySessionRow] = []
    /// The other tab's selection, put back when the user returns to it.
    @ObservationIgnored private var parkedSelection: [ActivityTable: String] = [:]

    /// When the report on screen arrived: the ages in it are as of then (the store keeps no time).
    @ObservationIgnored private var seenReport: CoreActivityReport?
    @ObservationIgnored private var seenAt = Date()

    /// What finds the GUI app that hosts a session (RD36: `HostAppResolver`, no process started, no Automation permission),
    /// and what brings it forward. A test replaces both.
    @ObservationIgnored var hostApp: (Int) -> HostApp? = { HostAppResolver.hostApp(of: pid_t(clamping: $0)) } {
        didSet { hosts = [:] }
    }
    /// The host app found for each pid since the report on screen arrived: every live row's menu asks on every draw (RD36:
    /// Show Terminal is disabled without one), and the walk up the process table is made once per pid per report.
    @ObservationIgnored private var hosts: [Int: HostApp?] = [:]
    @ObservationIgnored var activateHost: (HostApp) -> Bool = { HostAppResolver.activate($0) }
    @ObservationIgnored var copyToPasteboard: (String) -> Void = { text in
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    var isStopAlertOpen: Bool { !stopTargets.isEmpty }

    /// The route revision the confirmation opened at: an outside route or a page change closes it (`FrameRouter.revision`).
    @ObservationIgnored private(set) var stopRevision = 0

    // MARK: Inputs

    /// The page's input from the frame's store and route.
    func input(model: FrameModel, now: Date = Date()) -> ActivityPageInput {
        let store = model.store
        let world = store.world(now: now)
        let report = store.snapshot.activity
        return ActivityPageInput(
            clis: world.clis, sessions: world.sessions, failures: report?.failures ?? [], hasReport: report != nil,
            source: store.states[.activity],
            figure: world.figure(for: .activity, loading: store.loading, failed: store.failedEmpty),
            tab: tab, dismissed: dismissed, ticked: ticked, isSelecting: isSelecting, stopping: stopping,
            selection: model.router.route.selection, elapsedMs: elapsedMs(for: report, now: now), now: now, query: model.search.query)
    }

    /// Milliseconds since `report` was first seen; a new report starts the count again.
    func elapsedMs(for report: CoreActivityReport?, now: Date) -> Double {
        if report != seenReport {
            seenReport = report
            seenAt = now
            hosts = [:]
        }
        return max(0, now.timeIntervalSince(seenAt) * 1000)
    }

    // MARK: Tabs, select mode, ticks

    /// Another tab: its own selection comes back, select mode and ticks end (a tick never outlives the list it was made in).
    func show(_ next: ActivityTable, router: FrameRouter) {
        guard next != tab else { return }
        parkedSelection[tab] = router.route.selection
        tab = next
        endSelecting()
        router.select(parkedSelection[next])
    }

    /// An outside route to a session (the glance widget, GW6; `FrameRouter.go(to:)` runs it first): the Sessions tab, so the
    /// first-row rule finds the session shown and keeps it. `itemID` is `cli:sessionID`.
    func reveal(sessionItemID itemID: String, router: FrameRouter) {
        isPanelClosed = false
        guard tab != .sessions else { return }
        if router.route.page == .activity { parkedSelection[tab] = router.route.selection }
        tab = .sessions
        endSelecting()
    }

    /// The header's Select / Done.
    func toggleSelecting() {
        if isSelecting { endSelecting() } else { isSelecting = true }
    }

    func endSelecting() {
        isSelecting = false
        ticked = []
    }

    /// A tick enters select mode (Space on the selected row does the same as its checkbox).
    func toggleTick(_ id: String) {
        isSelecting = true
        if ticked.contains(id) { ticked.remove(id) } else { ticked.insert(id) }
    }

    /// Leaving the page: select mode and the confirmation close.
    func pageLeft() {
        endSelecting()
        stopTargets = []
    }

    // MARK: Stop

    /// Opens the confirmation for exactly `rows` (the panel's or a row's `Stop…`, or select mode's `Stop N…`). Rows that
    /// cannot be stopped are left out; with none, nothing opens. `revision` is the router's, so a page change closes it.
    func requestStop(_ rows: [ActivitySessionRow], revision: Int = 0) {
        stopTargets = rows.filter(\.canStop)
        stopRevision = revision
    }

    func cancelStop() { stopTargets = [] }

    /// The confirmed Stop. One session is one `FrameWrite.stop`; several are one write that calls `activity.stop` for each in
    /// turn, so the toast is one sentence (the mock: "Stopped 1 of 2 sessions. …"). The targets read Stopping until the core
    /// answered; select mode ends. The re-read then shows the ended rows; nothing is shown as ended before the core says so
    /// (AR4).
    @discardableResult
    func confirmStop(writes: FrameWrites) -> Task<Void, Never>? {
        let targets = stopTargets
        stopTargets = []
        guard !targets.isEmpty else { return nil }
        let ids = Set(targets.map(\.id))
        endSelecting()
        stopping.formUnion(ids)
        return Task {
            await writes.perform(Self.stopWrite(targets))
            stopping.subtract(ids)
        }
    }

    /// The write for `targets`. Pure apart from the core it is given, so a test runs it against a fake core.
    nonisolated static func stopWrite(_ targets: [ActivitySessionRow]) -> FrameWrite {
        let label = ActivityPageData.stoppedLabel(targets)
        if targets.count == 1 {
            let session = targets[0].session
            return FrameWrite.stop(cli: session.cli, sessionID: session.id, label: label, title: session.title, pid: session.pid)
        }
        let steps = targets.map { (pid: $0.session.pid, cli: $0.session.cli, id: $0.session.id) }
        return FrameWrite(control: Self.stopManyControl, label: label, touches: [.activity]) { core in
            var stopped: [Int] = []
            var refused: [(pid: Int, reason: String)] = []
            for step in steps {
                do {
                    let answer = try await ActivityStopAnswer.of { try await core.activityStop(cli: step.cli, id: step.id) }
                    if let reason = answer.reason { refused.append((step.pid, reason)) } else { stopped.append(step.pid) }
                } catch {
                    refused.append((step.pid, (error as? CoreError)?.message ?? CoreError.unexpectedMessage))
                }
            }
            guard let sentence = ActivityPageData.partialStop(stopped: stopped, refused: refused) else { return .done }
            // Some stopped: the partial toast, never the refusal, since something did change (Stop has no Undo).
            guard !stopped.isEmpty else { throw CoreError(sentence, status: 409) }
            return .entries([], label: sentence, isPartial: true)
        }
    }

    /// The pending key of select mode's Stop (one row's Stop is pending under `FrameWrite.stop`'s own key).
    nonisolated static let stopManyControl = "stop:many"

    nonisolated static func stopControl(_ row: ActivitySessionRow) -> String {
        "stop:\(row.session.cli.rawValue):\(row.session.id)"
    }

    // MARK: Show Terminal, copy, dismiss

    /// RD36: the app that runs the session, or nil (tmux, screen, ssh, a dead parent), which disables the button.
    func host(of row: ActivitySessionRow) -> HostApp? {
        guard row.isLive else { return nil }
        if let known = hosts[row.session.pid] { return known }
        let found = hostApp(row.session.pid)
        hosts[row.session.pid] = found
        return found
    }

    func showTerminal(_ row: ActivitySessionRow, toasts: ToastCenter) {
        guard let app = host(of: row) else {
            toasts.show(Self.noHost, tone: .danger)
            return
        }
        if activateHost(app) {
            toasts.show("Brought \(app.name ?? "the app that runs this session") to the front.")
        } else {
            toasts.show("\(app.name ?? "The terminal app") could not be brought to the front: it is no longer running.", tone: .danger)
        }
    }

    static let noHost = "Terminal app not found"

    func copySessionID(_ row: ActivitySessionRow, toasts: ToastCenter) {
        copyToPasteboard(row.session.id)
        toasts.show("Copied the session id.")
    }

    /// The whole command, never a cut one (the core cuts titles at 120 characters; v5 rule).
    func copyCommand(_ row: ActivityFailureRow, toasts: ToastCenter) {
        guard !row.item.isCut else {
            toasts.show("That command is longer than \(ActivityFailureTitle.limit) characters and SpaceVibe only has its start, so it was not copied.")
            return
        }
        copyToPasteboard(row.failure.title)
        toasts.show(ToastText.copiedCommand(row.failure.title, plain: "Copied the command."))
    }

    /// Hides a failure until SpaceVibe quits or it fails again. Not a write to any file: its Undo stays on its own toast
    /// (GLOSSARY Undo).
    func dismiss(_ row: ActivityFailureRow, toasts: ToastCenter, router: FrameRouter) {
        let before = dismissed
        dismissed.insert(row.item.dismissKey)
        if router.route.selection == row.id { router.select(nil) }
        toasts.show("Dismissed until SpaceVibe quits. It comes back if it fails again.", sessionUndo: false, undo: { [weak self] in
            self?.dismissed = before
            toasts.show("Restored the failed command.")
        })
    }
}

extension ActivityPageState {
    /// The one page state of this frame, kept with the `FrameModel` (`FrameModel.pageState`).
    static func of(_ model: FrameModel) -> ActivityPageState {
        model.pageState(ActivityPageState.self) { ActivityPageState() }
    }
}
