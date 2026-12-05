import Foundation
import SwiftUI
import Testing
@testable import SpaceVibe

/// Records every Stop and refuses the sessions the test names, with a 409 sentence like the core's.
private final class StopFakeCore: UnservedCore, @unchecked Sendable {
    private let lock = NSLock()
    private var _stopped: [String] = []
    var refuse: Set<String> = []
    var gone: Set<String> = []
    var alive: Set<String> = []

    var stopped: [String] { lock.withLock { _stopped } }

    override func activityStop(cli: CoreCLI, id: String) async throws -> CoreStopResult {
        lock.withLock { _stopped.append("\(cli.rawValue):\(id)") }
        if refuse.contains(id) { throw CoreError("The process could not be checked again, so nothing was sent to it.", status: 409) }
        if gone.contains(id) { throw CoreError("That session is no longer running.", status: 404) }
        return CoreStopResult(exited: !alive.contains(id))
    }
}

/// The Activity page on the dark mock (PT-R4): what each state shows, that the hero equals the sidebar, the grouping by
/// agent, the row marks and words, which rows Stop takes, the Stop write and each of its answers, Show Terminal without a
/// host app, and the Failures tab.
@Suite("Activity page")
@MainActor
struct ActivityPageTests {
    private let now = FrameTestData.now

    private func session(_ id: String, cli: CoreCLI = .claude, state: CoreSessionState, project: String? = "web",
                         lastWrite: Double? = nil, pid: Int = 100, title: String? = nil, tool: CoreActivityTool? = nil,
                         cost: Double? = nil, reason: String = "") -> CoreActivitySession {
        var s = FrameTestData.session(id, cli: cli, state: state)
        s.project = project
        s.lastWriteAgoMs = lastWrite
        s.pid = pid
        s.ageMs = 14 * 60_000
        s.currentTool = tool
        s.cost = cost.map { CoreActivityCost(usd: $0, estimated: true) }
        s.stateReason = reason
        if let title { s.title = title }
        return s
    }

    private func failure(_ key: String, cli: CoreCLI = .claude, kind: CoreFailureKind = .command, title: String = "pnpm lint",
                         count: Int = 1, exit: Int? = 1, last: String? = "2027-01-15T07:00:00.000Z", laterPass: String? = nil,
                         reason: String = "Lint errors in 3 files") -> CoreActivityFailure {
        CoreActivityFailure(kind: kind, cli: cli, key: key, title: title, count: count, exit: exit, reason: reason,
                            projects: ["web"], sessions: 2, first: nil, last: last, laterPass: laterPass,
                            hook: kind == .hook ? CoreActivityHookRef(hash: "h", event: "PostToolUse") : nil)
    }

    /// The page's input from a snapshot, through the same `FrameWorld` the sidebar reads.
    private func input(_ sessions: [CoreActivitySession], failures: [CoreActivityFailure] = [], registry: [CoreRegistryCLI] = FrameTestData.registry,
                       loading: Set<FrameSource> = [], failed: Set<FrameSource> = [], source: FrameSourceState? = .ready,
                       hasReport: Bool = true) -> ActivityPageInput {
        var snapshot = FrameTestData.snapshot(FrameTestData.loadout(), registry: registry)
        snapshot.activity = hasReport ? CoreActivityReport(sessions: sessions, failures: failures, files: [], unmeasurable: [],
                                                          stats: CoreActivityStats(logs: 1, truncated: 0)) : nil
        let world = FrameWorld(snapshot: snapshot, now: now)
        return ActivityPageInput(clis: world.clis, sessions: world.sessions, failures: failures, hasReport: hasReport, source: source,
                                 figure: world.figure(for: .activity, loading: loading, failed: failed), now: now,
                                 calendar: Self.utc)
    }

    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    // MARK: Hero and sidebar

    @Test("the hero is the waiting count when a session waits, else the running count, and equals the sidebar")
    func heroEqualsSidebar() throws {
        let waiting = ActivityPageData(input([session("a", state: .running), session("b", state: .waiting, title: "Fix login"),
                                              session("c", cli: .codex, state: .running)]))
        let hero = try #require(waiting.hero)
        #expect(hero.value == "1" && hero.label == "Waiting for you" && hero.unit == "session" && hero.sub == "Fix login" && hero.tone == .amber)
        let running = try #require(ActivityPageData(input([session("a", state: .running), session("c", cli: .codex, state: .running),
                                                           session("d", state: .idle)])).hero)
        #expect(running.value == "2" && running.label == "Running" && running.unit == "sessions" && running.sub == "Nothing is waiting for you")
        let none = try #require(ActivityPageData(input([])).hero)
        #expect(none.value == "0" && none.label == "Running")

        for sessions in [[session("b", state: .waiting)], [session("a", state: .running), session("x", state: .ended)], []] {
            var snapshot = FrameTestData.snapshot(FrameTestData.loadout())
            snapshot.activity = FrameTestData.activity(sessions)
            let world = FrameWorld(snapshot: snapshot, now: now)
            let sidebar = FrameSidebarValue(figure: world.figure(for: .activity, loading: [], failed: []), page: .activity)
            let hero = try #require(ActivityPageData(input(sessions)).hero?.value)
            #expect(sidebar.text == hero)
        }
    }

    @Test("reading, unreadable, a stale reading and a fresh one are told apart; the hero never shows a made-up zero")
    func phases() {
        let reading = ActivityPageData(input([], loading: [.activity], source: .loading, hasReport: false))
        #expect(reading.phase == .reading && reading.hero != nil && reading.hero?.value == nil)
        #expect(reading.tiles.count == 3 && reading.tiles.allSatisfy { $0.value == nil })
        let unreadable = ActivityPageData(input([], failed: [.activity], source: .failed("The core restarted."), hasReport: false))
        #expect(unreadable.phase == .unreadable("The core restarted.") && unreadable.hero == nil)
        let stale = ActivityPageData(input([session("a", state: .running)], source: .failed("The core restarted.")))
        #expect(stale.phase == .ready(staleReason: "The core restarted.") && stale.hero?.value == "1" && stale.isStale)
        #expect(ActivityPageData(input([])).phase == .ready(staleReason: nil))
    }

    @Test("the tiles: Running (or Waiting when none waits), Live sessions over agents, Failures with the cap; none while empty")
    func tiles() {
        let data = ActivityPageData(input([session("w", state: .waiting), session("r", state: .running, project: "payments-web"),
                                           session("e", state: .ended), session("c", cli: .codex, state: .idle)],
                                          failures: [failure("f1"), failure("f2")]))
        #expect(data.tiles.map(\.label) == ["Running", "Live sessions", "Failures"])
        #expect(data.tiles[0].value == "1" && data.tiles[0].sub == "In payments-web")
        #expect(data.tiles[1].value == "3" && data.tiles[1].unit == "sessions" && data.tiles[1].sub == "In 2 agents")
        #expect(data.tiles[2].value == "2" && data.tiles[2].sub == "Latest 200 kept")
        let noneWaiting = ActivityPageData(input([session("r", state: .running)]))
        #expect(noneWaiting.tiles[0].label == "Waiting for you" && noneWaiting.tiles[0].value == "0")
        let empty = ActivityPageData(input([]))
        #expect(empty.isEmpty && empty.tiles.isEmpty)
    }

    @Test("the card head: live and ended counts and Updating live; Not updating while stale; the group captions")
    func captions() {
        let rows = [session("w", state: .waiting), session("r", state: .running), session("i", state: .idle),
                    session("e", state: .ended), session("u", cli: .codex, state: .unmeasurable)]
        let data = ActivityPageData(input(rows))
        #expect(data.headCaption == "4 live · 1 ended · Updating live")
        #expect(data.groups.map(\.caption) == ["1 waiting · 1 running · 1 idle · 1 ended", "1 unmeasurable"])
        #expect(ActivityPageData(input(rows, source: .failed("x"))).headCaption == "4 live · 1 ended · Not updating")
        var failures = input(rows, failures: [failure("f1")])
        failures.tab = .failures
        #expect(ActivityPageData(failures).headCaption == "Latest 200 kept · Updating live")
        #expect(ActivityPageData(input([])).headCaption == "Updating live")
    }

    // MARK: Grouping

    @Test("sessions group by agent in registry order: waiting first, then running, idle, ended, unmeasurable")
    func groupedByCLI() {
        let data = ActivityPageData(input([
            session("e", state: .ended), session("u", cli: .codex, state: .unmeasurable), session("i", state: .idle),
            session("r", state: .running), session("w", state: .waiting), session("cr", cli: .codex, state: .running),
        ]))
        #expect(data.groups.map(\.cli.id) == ["claude", "codex"])
        #expect(data.groups[0].rows.map(\.session.id) == ["w", "r", "i", "e"])
        #expect(data.groups[1].rows.map(\.session.id) == ["cr", "u"])
        #expect(data.visibleIDs == ["claude:w", "claude:r", "claude:i", "claude:e", "codex:cr", "codex:u"])
    }

    @Test("at 10 CLIs only CLIs with a session get a group, in registry order, the same shape as at 2")
    func tenCLIs() {
        let registry = FrameTestData.registry(count: 10)
        let sessions = [session("c", cli: .codex, state: .running), session("a", state: .waiting)]
        let data = ActivityPageData(input(sessions, registry: registry))
        #expect(registry.count == 10 && data.groups.map(\.cli.id) == ["claude", "codex"])
        #expect(data.hero?.value == "1" && data.hero?.label == "Waiting for you")
    }

    // MARK: Rows

    @Test("each state has its mark, word and ink: loader, message glyph, quiet dot, question glyph, none once ended; Stopping greys it")
    func marks() {
        let rows = ActivityPageData(input([
            session("r", state: .running), session("w", state: .waiting), session("i", state: .idle),
            session("u", state: .unmeasurable), session("e", state: .ended, lastWrite: 8 * 60_000),
        ])).sessionRows
        let byID = Dictionary(uniqueKeysWithValues: rows.map { ($0.session.id, $0) })
        #expect(byID["r"]?.mark == .glyph(.circleNotch, .ok) && byID["r"]?.stateWord == "Running" && byID["r"]?.wordInk == .ok)
        #expect(byID["w"]?.mark == .glyph(.chatCircleDots, .attention) && byID["w"]?.stateWord == "Waiting for you")
        #expect(byID["i"]?.mark == .dot && byID["i"]?.stateWord == "Idle" && byID["i"]?.isWordRegular == true)
        #expect(byID["u"]?.mark == .glyph(.question, .quiet) && byID["u"]?.stateWord == "Unmeasurable")
        #expect(byID["e"]?.mark == RowStateMark.none && byID["e"]?.stateWord == "Ended")
        let stopping = ActivitySessionRow(session("r", state: .running), cliName: "Claude Code", elapsedMs: 0, isStopping: true)
        #expect(stopping.mark == .glyph(.circleNotch, .quiet) && stopping.stateWord == "Stopping" && stopping.badge.label == "Stopping")
    }

    @Test("a row says No project for a session without one, shows the open call, and never shows a cost of 0")
    func rowWords() {
        let waiting = ActivitySessionRow(session("w", state: .waiting, project: nil, cost: 0.64, reason: "Waiting for approval"),
                                         cliName: "Claude Code", elapsedMs: 0)
        #expect(waiting.subLine == RowSubLine(lead: "No project", text: "No tool running") && waiting.project == "No project")
        #expect(waiting.prose == ActivitySessionRow.answerNote && waiting.stats.map(\.figure) == ["14", "$0.64", "–"])
        let running = ActivitySessionRow(session("r", state: .running, project: "", lastWrite: 3_000,
                                                 tool: CoreActivityTool(name: "Bash", target: "pnpm test"),
                                                 reason: "Running a shell command."), cliName: "Claude Code", elapsedMs: 0)
        #expect(running.subLine == RowSubLine(lead: "No project", code: "Bash", text: "pnpm test"))
        #expect(running.subLine.plain == "No project · Bash pnpm test")
        #expect(running.ageCell == "14 min" && running.badgeNote == "Running a shell command." && running.process == "100")
        #expect(running.stats.map(\.figure) == ["14", "–", "3 s"] && running.stats[1].unit.isEmpty && running.costNote != nil)
        #expect(running.panelSubLine == "Session · running · Claude Code")
        let ended = ActivitySessionRow(session("e", state: .ended, lastWrite: 8 * 60_000, tool: CoreActivityTool(name: "Bash", target: "x")),
                                       cliName: "Claude Code", elapsedMs: 0)
        #expect(ended.ageCell == "ended 8 min ago" && ended.process == "Exited" && ended.currentTool == nil)
        #expect(ended.subLine.text == "No tool running" && ended.stats.last?.label == "Ended")
        let unknown = ActivitySessionRow(session("u", state: .unmeasurable, project: nil,
                                                 reason: "State unmeasurable: Codex writes no log until the first prompt."),
                                         cliName: "Codex", elapsedMs: 0)
        #expect(unknown.unmeasurableReason == "Codex writes no log until the first prompt.")
        #expect(unknown.subLine == RowSubLine(lead: "No project", text: "Codex writes no log until the first prompt."))
        #expect(unknown.prose == unknown.unmeasurableReason && unknown.noToolNote.hasPrefix("Not known"))
    }

    @Test("recent times read just now, then seconds, then the span; a span splits into its figure and unit")
    func recentWords() {
        #expect(ActivityFormat.recent(400) == "just now" && ActivityFormat.recent(2_000) == "2 s" && ActivityFormat.recent(59_000) == "59 s")
        #expect(ActivityFormat.recent(6 * 60_000) == ActivityFormat.span(6 * 60_000))
        #expect(ActivityFormat.figureAndUnit("52 min") == ("52", "min") && ActivityFormat.figureAndUnit("now") == ("now", ""))
    }

    // MARK: Ticks and Stop

    @Test("Stop takes only ticked rows that are shown, live and stoppable; select mode is Sessions only; a stale reading stops nothing")
    func picks() {
        var base = input([
            session("a", state: .running), session("b", state: .waiting), session("e", state: .ended),
            session("pid:7:unknown", cli: .codex, state: .running), session("c", cli: .codex, state: .idle),
        ])
        base.ticked = ["claude:a", "claude:e", "codex:pid:7:unknown", "codex:c"]
        base.isSelecting = true
        let data = ActivityPageData(base)
        #expect(data.stoppableIDs == ["claude:b", "claude:a", "codex:c"])
        #expect(data.picks.map(\.id) == ["claude:a", "codex:c"] && data.stopPicksTitle == "Stop 2…")
        #expect(data.selectTitle == "Done" && data.canSelect)
        var hidden = base
        hidden.query = FrameSearchQuery("Codex")
        #expect(ActivityPageData(hidden).picks.map(\.id) == ["codex:c"], "a tick the search hides stops nothing")
        var failures = base
        failures.tab = .failures
        #expect(!ActivityPageData(failures).canSelect)
        var stale = base
        stale.source = .failed("The core restarted.")
        let staleData = ActivityPageData(stale)
        #expect(staleData.picks.isEmpty && staleData.stoppableIDs.isEmpty && !staleData.canStop(staleData.sessionRows[0]))
        var stopping = base
        stopping.stopping = ["claude:a"]
        #expect(ActivityPageData(stopping).picks.map(\.id) == ["codex:c"], "a session already stopping is not stopped twice")
        var off = base
        off.isSelecting = false
        #expect(ActivityPageData(off).selectTitle == "Select")
    }

    @Test("the session menu holds Show Terminal, Stop… and Copy Session ID; Stop is off for an ended row or one the core cannot name")
    func rowActions() {
        let model = FrameModel(core: StopFakeCore(), toasts: ToastCenter(announce: false))
        let state = ActivityPageState()
        state.hostApp = { _ in nil }
        let context = ActivityPageContext(model: model, state: state)
        let rows = ActivityPageData(input([session("a", state: .running), session("e", state: .ended),
                                           session("pid:7:unknown", cli: .codex, state: .running)])).sessionRows
        let toasts = ToastCenter(announce: false)
        let actions = rows.map { context.actions(for: $0, toasts: toasts) }
        // The buttons are the panel's: every row action is a menu item, a shortcut and an accessibility action.
        #expect(actions.allSatisfy { $0.allSatisfy(\.isMenuOnly) })
        #expect(actions.map { $0.map(\.id) } == [["showTerminal", "stop", "copyID"], ["stop", "copyID"], ["showTerminal", "stop", "copyID"]])
        let stops = actions.compactMap { $0.first { $0.id == "stop" } }
        #expect(stops.map(\.isEnabled) == [true, false, false] && stops.allSatisfy { $0.isDestructive && $0.title == "Stop…" })
        #expect(actions.allSatisfy { FrameRowAction.conflicts(in: $0).isEmpty })
        #expect(actions[0][0].shortcut == .showTerminal && !actions[0][0].isDestructive)
    }

    @Test("Show Terminal in a session's menu brings its host app forward; with none it is disabled and says so (RD36); one lookup per pid")
    func showTerminalFromTheMenu() throws {
        let model = FrameModel(core: StopFakeCore(), toasts: ToastCenter(announce: false))
        let state = ActivityPageState()
        var lookups: [Int] = [], activated: [String] = []
        state.hostApp = { pid in
            lookups.append(pid)
            return pid == 4242 ? HostApp(pid: 99, bundleIdentifier: "com.apple.Terminal", name: "Terminal") : nil
        }
        state.activateHost = { app in activated.append(app.name ?? ""); return true }
        let context = ActivityPageContext(model: model, state: state)
        let rows = ActivityPageData(input([session("a", state: .waiting, pid: 4242), session("b", state: .running, pid: 7)])).sessionRows
        let toasts = ToastCenter(announce: false)
        let actions = rows.map { context.actions(for: $0, toasts: toasts) }
        // A second draw of the same rows asks nothing new.
        _ = rows.map { context.actions(for: $0, toasts: toasts) }
        #expect(lookups.sorted() == [7, 4242], "one lookup per pid, not one per draw")
        let hosted = try #require(actions.flatMap { $0 }.first { $0.id == "showTerminal" && $0.isEnabled })
        #expect(hosted.title == "Show Terminal")
        hosted.perform()
        #expect(activated == ["Terminal"] && toasts.current?.message.contains("Terminal") == true)
        // No host app (tmux, screen, ssh): the same line, disabled, in the words the inspector uses.
        let bare = actions.flatMap { $0 }.filter { $0.id == "showTerminal" && !$0.isEnabled }
        #expect(bare.map(\.title) == [ActivityPageState.noHost] && bare.allSatisfy(\.isMenuOnly))
    }

    @Test("a failure's menu holds Copy Command and Dismiss on ⇧⌘D; their buttons are the panel's")
    func failureActions() throws {
        let model = FrameModel(core: StopFakeCore(), toasts: ToastCenter(announce: false))
        let state = ActivityPageState()
        let context = ActivityPageContext(model: model, state: state)
        var failures = input([session("a", state: .running)], failures: [failure("pnpm lint")])
        failures.tab = .failures
        let row = try #require(ActivityPageData(failures).failures.first)
        let toasts = ToastCenter(announce: false)
        let actions = context.actions(for: row, toasts: toasts)
        #expect(actions.map(\.id) == ["copyCommand", "dismiss"] && actions.allSatisfy(\.isMenuOnly))
        #expect(actions[1].shortcut == .dismiss && FrameRowAction.conflicts(in: actions).isEmpty)
        actions[1].perform()
        #expect(state.dismissed == [row.item.dismissKey])
    }

    @Test("Space ticks the selected session while it can be stopped; never an ended one, and nothing on Failures")
    func spaceTicks() {
        let base = input([session("a", state: .running), session("e", state: .ended)])
        let data = ActivityPageData(base)
        #expect(data.spaceTicks("claude:a") == "claude:a")
        #expect(data.spaceTicks("claude:e") == nil && data.spaceTicks(nil) == nil)
        var failures = base
        failures.tab = .failures
        #expect(ActivityPageData(failures).spaceTicks("claude:a") == nil)
    }

    @Test("a call with no target is its name alone on the second line")
    func toolBlockWithoutTarget() {
        let bare = ActivitySessionRow(session("t", state: .running, tool: CoreActivityTool(name: "TodoWrite", target: "")), cliName: "Claude Code", elapsedMs: 0)
        #expect(bare.subLine == RowSubLine(lead: "web", code: "TodoWrite", text: "") && bare.subLine.plain == "web · TodoWrite")
        #expect(bare.tool == "TodoWrite")
    }

    @Test("the alert names exactly what was asked, capped at 5 with and N more; a row that cannot stop is left out")
    func stopAlert() {
        let state = ActivityPageState()
        let rows = ActivityPageData(input((0..<7).map { session("s\($0)", state: .running, pid: 1000 + $0) } + [session("e", state: .ended)])).sessionRows
        state.requestStop(rows)
        #expect(state.stopTargets.count == 7 && state.isStopAlertOpen)
        let text = ActivityPageData.stopText(state.stopTargets)
        #expect(text.title == "Stop 7 sessions?" && text.lines.count == 6 && text.lines.last == "and 2 more sessions")
        #expect(text.confirmTitle == "Stop 7 Sessions" && text.message.contains("This can’t be undone."))
        state.cancelStop()
        #expect(!state.isStopAlertOpen)
        state.requestStop([rows.last!])
        #expect(!state.isStopAlertOpen)
    }

    @Test("one Stop goes through FrameWrite.stop and toasts the title and pid without Undo; select mode ends; Stopping until it answers")
    func stopOne() async {
        let core = StopFakeCore()
        let toasts = ToastCenter(announce: false)
        let model = FrameModel(core: core, toasts: toasts)
        let state = ActivityPageState()
        let row = ActivityPageData(input([session("a", state: .running, pid: 48211, title: "Fix flaky checkout test")])).sessionRows[0]
        state.toggleTick(row.id)
        #expect(state.isSelecting)
        state.requestStop([row])
        let task = state.confirmStop(writes: model.writes)
        #expect(state.stopping == ["claude:a"] && !state.isSelecting && state.ticked.isEmpty)
        await task?.value
        #expect(core.stopped == ["claude:a"] && state.stopping.isEmpty)
        #expect(toasts.current?.message == "Stopped “Fix flaky checkout test”. SIGTERM sent to pid 48211. This can’t be undone."
            && toasts.current?.action == nil)
        #expect(!state.isStopAlertOpen)
        // Cancel stops nothing.
        state.requestStop([row])
        state.cancelStop()
        #expect(state.confirmStop(writes: model.writes) == nil && core.stopped.count == 1)
    }

    @Test("Stop's other answers: still running after 3 s, gone (404) and refused (409) each toast their sentence, amber, no Undo")
    func stopAnswers() async {
        let core = StopFakeCore()
        core.alive = ["alive"]
        core.gone = ["gone"]
        core.refuse = ["refused"]
        let toasts = ToastCenter(announce: false)
        let model = FrameModel(core: core, toasts: toasts)
        let rows = ActivityPageData(input([session("alive", state: .running, pid: 1, title: "A"), session("gone", state: .running, pid: 2, title: "G"),
                                           session("refused", state: .running, pid: 3, title: "R")])).sessionRows
        let expected = [
            "alive": "SIGTERM sent to pid 1. Still running after 3 s. SpaceVibe sends no second signal.",
            "gone": "Not running any more: “G” had already exited. Nothing was sent.",
            "refused": "The process could not be checked again, so nothing was sent to it.",
        ]
        for row in rows {
            #expect(await model.writes.perform(ActivityPageState.stopWrite([row])))
            #expect(toasts.current?.message == expected[row.session.id] && toasts.current?.tone == .partial && toasts.current?.action == nil)
        }
    }

    @Test("the Stop answer sorts exited, 404 and 409, and leaves any other refusal an error")
    func stopAnswerMapping() async throws {
        #expect(try await ActivityStopAnswer.of { CoreStopResult(exited: true) } == .stopped)
        #expect(try await ActivityStopAnswer.of { CoreStopResult(exited: false) } == .stillRunning)
        #expect(try await ActivityStopAnswer.of { throw CoreError("gone", status: 404) } == .gone("gone"))
        #expect(try await ActivityStopAnswer.of { throw CoreError("why", status: 409) } == .unverified("why"))
        await #expect(throws: CoreError.self) { _ = try await ActivityStopAnswer.of { throw CoreError("no", status: 403) } }
        #expect(ActivityStopAnswer.stopped.sentence(title: "T", pid: 1) == nil && ActivityStopAnswer.stopped.reason == nil)
        #expect(ActivityStopAnswer.stillRunning.reason == "SIGTERM sent, still running after 3 s.")
    }

    @Test("several Stops are one write and one toast; a partial refusal is the partial toast naming what stopped and what did not")
    func stopMany() async {
        let core = StopFakeCore()
        core.refuse = ["b"]
        let toasts = ToastCenter(announce: false)
        let model = FrameModel(core: core, toasts: toasts)
        let rows = ActivityPageData(input([session("a", state: .running, pid: 48211), session("b", state: .waiting, pid: 47990)])).sessionRows
        let ok = await model.writes.perform(ActivityPageState.stopWrite(rows))
        // Something stopped, so it is never shown as a refusal (RB-V1 finding 6).
        #expect(ok && Set(core.stopped) == ["claude:a", "claude:b"])
        #expect(toasts.current?.tone == .partial && toasts.current?.action == nil)
        #expect(toasts.current?.message
            == "Stopped 1 of 2 sessions: pid 48211. Not stopped: pid 47990. The process could not be checked again, so nothing was sent to it.")
        // Every one refused is the refusal.
        core.refuse = ["a", "b"]
        #expect(await model.writes.perform(ActivityPageState.stopWrite(rows)) == false)
        let refusal = toasts.current?.message ?? ""
        #expect(toasts.current?.tone == .danger && refusal == "Stopped 0 of 2 sessions. Not stopped: pid 47990 and pid 48211. "
                + "pid 47990: The process could not be checked again, so nothing was sent to it.")
        core.refuse = []
        #expect(await model.writes.perform(ActivityPageState.stopWrite(rows)))
        #expect(toasts.current?.message == "Stopped 2 sessions. This can’t be undone." && toasts.current?.action == nil)
    }

    // MARK: Show Terminal

    @Test("Show Terminal brings the host app forward; with no host app the button says Terminal app not found and is off")
    func showTerminal() {
        let toasts = ToastCenter(announce: false)
        let state = ActivityPageState()
        let row = ActivityPageData(input([session("a", state: .waiting, pid: 4242)])).sessionRows[0]
        var activated: [pid_t] = []
        state.hostApp = { $0 == 4242 ? HostApp(pid: 77, bundleIdentifier: "com.example.term", name: "Term") : nil }
        state.activateHost = { activated.append($0.pid); return true }
        #expect(state.host(of: row)?.pid == 77)
        state.showTerminal(row, toasts: toasts)
        #expect(activated == [77] && toasts.current?.message == "Brought Term to the front.")
        state.hostApp = { _ in nil }
        #expect(state.host(of: row) == nil)
        state.showTerminal(row, toasts: toasts)
        #expect(activated == [77] && toasts.current?.message == "Terminal app not found")
        let ended = ActivityPageData(input([session("e", state: .ended)])).sessionRows[0]
        state.hostApp = { _ in HostApp(pid: 1, bundleIdentifier: nil, name: nil) }
        #expect(state.host(of: ended) == nil)
    }

    // MARK: Failures

    @Test("failures list most failures first, name a Hook by its script, and word exit, count, projects and a later pass")
    func failures() {
        var base = input([], failures: [
            failure("f2", count: 6, laterPass: "2027-01-15T07:30:00.000Z"),
            failure("f1", kind: .hook, title: "sh '$HOME/.claude/scripts/post-edit-format.sh'", count: 14, exit: 127),
            failure("f3", cli: .codex, title: "cargo test --workspace", count: 3, exit: nil, last: "2027-01-14T07:00:00.000Z"),
        ])
        base.tab = .failures
        let data = ActivityPageData(base)
        #expect(data.failures.map(\.failure.key) == ["f1", "f2", "f3"])
        #expect(data.failures[0].title == "post-edit-format.sh" && data.failures[0].countText == "14 times")
        #expect(data.failures[0].panelSubLine == "Failed Hook · PostToolUse · exit 127 · Claude")
        #expect(data.failures[1].subLine == RowSubLine(lead: "web", text: "Lint errors in 3 files"))
        #expect(data.failures[1].passedAgain != nil && data.failures[2].passedAgain == nil)
        #expect(data.failures[2].exitText == "no exit code" && data.failures[2].panelSubLine == "Failed command · no exit code · Codex")
        #expect(data.failureGroups.map(\.caption) == ["2 failures", "1 command"])
        #expect(data.visibleIDs == data.failures.map(\.id))
        base.dismissed = [data.failures[0].item.dismissKey]
        #expect(ActivityPageData(base).failures.map(\.failure.key) == ["f2", "f3"])
    }

    @Test("Dismiss hides a failure with its own Undo; Copy Command refuses a command the core cut")
    func dismissAndCopy() {
        let toasts = ToastCenter(announce: false)
        let model = FrameModel(core: StopFakeCore(), toasts: toasts)
        let state = ActivityPageState()
        var copied: [String] = []
        state.copyToPasteboard = { copied.append($0) }
        var base = input([], failures: [failure("f1", title: "pnpm lint")])
        base.tab = .failures
        let row = ActivityPageData(base).failures[0]
        model.router.select(row.id)
        state.dismiss(row, toasts: toasts, router: model.router)
        #expect(state.dismissed.contains(row.item.dismissKey) && model.router.route.selection == nil)
        #expect(toasts.current?.action?.title == "Undo")
        toasts.current?.action?.run()
        #expect(state.dismissed.isEmpty)
        state.copyCommand(row, toasts: toasts)
        #expect(copied == ["pnpm lint"] && toasts.current?.message == "Copied the command.")
        let cut = ActivityFailureRow(failure("f9", title: String(repeating: "x", count: 119) + "\u{2026}"), cliName: "Claude", now: now, calendar: Self.utc)
        state.copyCommand(cut, toasts: toasts)
        #expect(copied.count == 1 && toasts.current?.message.contains("only has its start") == true)
    }

    @Test("a failure without a reason has no stray separator, no empty Reason fact and no trailing comma (break-ui, RB-F3)",
          arguments: ["", "  ", "\n"])
    func emptyReason(reason: String) {
        let row = ActivityFailureRow(failure("f1", reason: reason), cliName: "Claude", now: now, calendar: Self.utc)
        #expect(row.reason == nil)
        #expect(row.subLine == RowSubLine(lead: "web", text: nil) && row.subLine.plain == "web")
        #expect(row.facts.map(\.label) == ["Projects"])
        #expect(row.spoken == "pnpm lint, Claude, failed 1 time, exit 1")
        let given = ActivityFailureRow(failure("f2"), cliName: "Claude", now: now, calendar: Self.utc)
        #expect(given.facts.map(\.label) == ["Reason", "Projects"] && given.spoken.hasSuffix(", Lint errors in 3 files"))
    }

    @Test("Copy Command says so when the command it copies had credentials masked (S-R3)")
    func copyMasked() {
        let toasts = ToastCenter(announce: false)
        let state = ActivityPageState()
        var copied: [String] = []
        state.copyToPasteboard = { copied.append($0) }
        var base = input([], failures: [failure("f1", title: "curl -H 'Authorization: Bearer •••' https://api.example.com")])
        base.tab = .failures
        state.copyCommand(ActivityPageData(base).failures[0], toasts: toasts)
        #expect(copied.count == 1 && toasts.current?.message == ToastText.copiedMasked)
    }

    // MARK: Page state

    @Test("switching tabs keeps each tab's own selection and ends select mode; leaving the page closes the alert")
    func tabs() {
        let model = FrameModel(core: StopFakeCore(), toasts: ToastCenter(announce: false), route: FrameRoute(page: .activity))
        let state = ActivityPageState()
        model.router.select("claude:a")
        state.toggleTick("claude:a")
        state.show(.failures, router: model.router)
        #expect(state.tab == .failures && model.router.route.selection == nil && state.ticked.isEmpty && !state.isSelecting)
        model.router.select("claude:command:k")
        state.show(.sessions, router: model.router)
        #expect(model.router.route.selection == "claude:a")
        state.show(.failures, router: model.router)
        #expect(model.router.route.selection == "claude:command:k" && model.router.route.page == .activity)
        let row = ActivityPageData(input([session("a", state: .running)])).sessionRows[0]
        state.requestStop([row])
        state.toggleSelecting()
        state.pageLeft()
        #expect(!state.isStopAlertOpen && !state.isSelecting)
    }

    @Test("Select and Done toggle select mode; Done clears the ticks")
    func selectMode() {
        let state = ActivityPageState()
        state.toggleSelecting()
        #expect(state.isSelecting)
        state.toggleTick("claude:a")
        #expect(state.ticked == ["claude:a"])
        state.toggleSelecting()
        #expect(!state.isSelecting && state.ticked.isEmpty)
    }

    @Test("the page state lives with the frame's model: one per model")
    func stateLivesWithModel() {
        let one = FrameModel(core: StopFakeCore(), toasts: ToastCenter(announce: false))
        let two = FrameModel(core: StopFakeCore(), toasts: ToastCenter(announce: false))
        #expect(ActivityPageState.of(one) === ActivityPageState.of(one))
        #expect(ActivityPageState.of(one) !== ActivityPageState.of(two))
    }

    @Test("ages move on from when a report was first seen, and start again with a new report")
    func elapsed() {
        let state = ActivityPageState()
        let report = FrameTestData.activity([session("a", state: .running)])
        #expect(state.elapsedMs(for: report, now: now) == 0)
        #expect(state.elapsedMs(for: report, now: now.addingTimeInterval(90)) == 90_000)
        #expect(state.elapsedMs(for: FrameTestData.activity([]), now: now.addingTimeInterval(120)) == 0)
    }

    @Test("the segmented control's arrow step stays inside its segments")
    func segmentStep() {
        let segments = ActivityTable.allCases.map { FrameSegment(id: $0.rawValue, title: $0.title) }
        #expect(FrameSegmentedControl.step(from: "sessions", by: 1, in: segments) == "failures")
        #expect(FrameSegmentedControl.step(from: "failures", by: 1, in: segments) == "failures")
        #expect(FrameSegmentedControl.step(from: "sessions", by: -1, in: segments) == "sessions")
    }

    // MARK: RB-F2

    @Test("a session of a CLI the core cannot name groups under the registry CLI the input gives it; its id follows")
    func sessionCLIs() {
        let registry = FrameTestData.registry(count: 10)
        var page = input([session("a", state: .running), session("x", state: .idle, lastWrite: 60_000)], registry: registry)
        page.sessionCLIs = ["x": "cli4"]
        let data = ActivityPageData(page)
        #expect(data.groups.map(\.cli.id) == ["claude", "cli4"])
        #expect(data.groups[1].rows.map(\.id) == ["cli4:x"])
        #expect(data.groups[1].rows[0].cliName == registry.first { $0.id == "cli4" }?.name)
    }

    @Test("the shots: Failures pins the tab, each Stop answer is the real sentence, the mock's names pair with the files")
    func shotStates() {
        #expect(ActivityShotState.failures.preview().tab == .failures)
        #expect(ActivityShotState.normal.fileStem == "frame-activity" && ActivityShotState.stopAlive.fileStem == "frame-activity-stop-alive")
        #expect(ActivityShotState.stopDialog.fileStem == "frame-overlay-stop")
        #expect(ActivityShotState.stopRefused.toast?.tone == .partial)
        #expect(ActivityShotState.stopAlive.toast?.message.hasPrefix("SIGTERM sent to pid") == true)
        #expect(ActivityShotState.stopped.toast?.message.hasSuffix("This can’t be undone.") == true)
        #expect(ActivityShotState.normal.toast == nil)
    }

    @Test("the first-row rule waits for a reading: before it the widget's session survives (RD44)")
    func firstRowWaitsForReading() {
        let reading = ActivityPageData(input([], source: .loading, hasReport: false))
        #expect(reading.isReading)
        let ready = ActivityPageData(input([session("a", state: .running)]))
        #expect(!ready.isReading)
        let router = FrameRouter(FrameRoute.session("claude:zzz"))
        router.keepSelection(onPage: .activity, among: ready.visibleIDs)
        #expect(router.route.selection == "claude:a")
    }

    @Test("a two-line row's mark column is 16 pt, the mock's .gl")
    func glyphColumn() {
        #expect(FigureListRole.twoLineGlyphColumn == SizeRole.icon16)
    }
}
