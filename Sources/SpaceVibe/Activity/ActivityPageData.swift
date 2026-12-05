import Foundation

/// The two tabs of the Activity page (the mock's `tabs(…)` pills in the list card's head): Sessions and Failures. There is no
/// Files tab (D70, RD21): the core still reports edited files, the page does not show them.
enum ActivityTable: String, CaseIterable, Identifiable, Sendable {
    case sessions, failures

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sessions: "Sessions"
        case .failures: "Failures"
        }
    }
}

/// Where the activity source stands for the page (RD-R13): still reading with nothing to show, unreadable with nothing read
/// before, or a reading to show, with the core's sentence when the latest refresh failed and the last reading is kept.
enum ActivityPhase: Equatable, Sendable {
    case reading
    case unreadable(String)
    case ready(staleReason: String?)
}

/// What the page reads from the store, the page state and the clock: every input of `ActivityPageData`, so a test or a shot
/// can hand one over without a store.
struct ActivityPageInput: Sendable {
    /// The shown CLIs in registry order (`FrameWorld.clis`).
    var clis: [CoreRegistryCLI]
    /// `FrameWorld.sessions`: the report's sessions of the shown CLIs, ended ones included (the core keeps them 15 minutes).
    var sessions: [CoreActivitySession]
    /// The registry CLI of a session the core's `CoreCLI` cannot name, by session id (a test's sessions of other CLIs).
    /// Every other session belongs to `session.cli`.
    var sessionCLIs: [String: String] = [:]
    var failures: [CoreActivityFailure]
    var hasReport: Bool
    /// The store's state of `.activity`; nil before the first read starts.
    var source: FrameSourceState?
    /// `FrameWorld.figure(for: .activity, …)`, the same value the sidebar shows (AR3).
    var figure: PageFigure
    var tab: ActivityTable = .sessions
    var dismissed: Set<String> = []
    var ticked: Set<String> = []
    /// Select mode (notshown.md, RD40): the rows show their checkboxes and the panel reviews the ticked sessions.
    var isSelecting = false
    /// The rows whose Stop the core is answering (`FrameWrites.isPending`): they read Stopping.
    var stopping: Set<String> = []
    /// The route's selection on the tab showing.
    var selection: String?
    /// Milliseconds since the report arrived: the ages in it are as of then.
    var elapsedMs: Double = 0
    var now = Date()
    var calendar = Calendar.current
    /// The header's search (⌘F): both tabs keep only the rows it matches; the hero counts every session.
    var query = FrameSearchQuery("")
}

/// One session as the list and the panel show it (the mock's `row` and `detail`). Pure wording over the core's session.
struct ActivitySessionRow: Identifiable, Equatable, Sendable {
    let session: CoreActivitySession
    /// The registry id of the session's CLI: `session.cli`, unless the input names another (`ActivityPageInput.sessionCLIs`).
    let cliID: String
    let cliName: String
    /// The core is answering this row's Stop.
    let isStopping: Bool
    /// The session's age and last write, moved on by the time since the report.
    let ageMs: Double?
    let lastWriteAgoMs: Double?

    init(_ session: CoreActivitySession, cliID: String? = nil, cliName: String, elapsedMs: Double, isStopping: Bool = false) {
        self.session = session
        self.cliID = cliID ?? session.cli.rawValue
        self.cliName = cliName
        self.isStopping = isStopping && session.state != .ended
        ageMs = session.ageMs.map { $0 + elapsedMs }
        lastWriteAgoMs = session.lastWriteAgoMs.map { $0 + elapsedMs }
    }

    /// The same shape as the glance widget's and the route's session id (`FrameRoute.session`).
    var id: String { "\(cliID):\(session.id)" }
    /// The session has a process (the mock's `LIVE`): every state but ended.
    var isLive: Bool { session.state != .ended }
    /// Stop needs a live process the core can name again: an id ending `:unknown` cannot authorize it (core-protocol.md).
    var canStop: Bool { isLive && !session.id.hasSuffix(":unknown") }
    var isWaiting: Bool { session.state == .waiting }

    /// The state as the list words it (the mock's `WORD`). The core has no done state, so an idle session reads Idle.
    var stateWord: String {
        if isStopping { return "Stopping" }
        switch session.state {
        case .running: return "Running"
        case .waiting: return "Waiting for you"
        case .idle: return "Idle"
        case .ended: return "Ended"
        case .unmeasurable: return "Unmeasurable"
        }
    }

    /// The row's mark: running and stopping a loader (green, grey while stopping), waiting the message glyph in amber,
    /// unmeasurable the question glyph, idle a quiet dot, ended none.
    var mark: RowStateMark {
        if isStopping { return .glyph(.circleNotch, .quiet) }
        switch session.state {
        case .running: return .glyph(.circleNotch, .ok)
        case .waiting: return .glyph(.chatCircleDots, .attention)
        case .unmeasurable: return .glyph(.question, .quiet)
        case .idle: return .dot
        case .ended: return .none
        }
    }

    var wordInk: RowStateInk {
        if isStopping { return .plain }
        switch session.state {
        case .running: return .ok
        case .waiting: return .attention
        case .unmeasurable: return .quiet
        case .idle, .ended: return .plain
        }
    }

    var isWordRegular: Bool { !isStopping && [.idle, .ended, .unmeasurable].contains(session.state) }

    /// The core's sentence for a state SpaceVibe cannot read (RD62, notshown.md: the engine's sentence for each reason code).
    var unmeasurableReason: String? {
        guard session.state == .unmeasurable else { return nil }
        let text = session.stateReason.replacingOccurrences(of: "State unmeasurable: ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    /// RD-R17: a session with no project reads "No project", never empty.
    var project: String {
        guard let name = session.project, !name.isEmpty else { return "No project" }
        return name
    }

    var hasProject: Bool { !(session.project ?? "").isEmpty }

    /// The second line: the project, then the open tool call, the unmeasurable sentence, or "No tool running".
    var subLine: RowSubLine {
        if let reason = unmeasurableReason { return RowSubLine(lead: project, text: reason) }
        if session.state != .ended, let tool = session.currentTool {
            return RowSubLine(lead: project, code: tool.name, text: tool.target)
        }
        return RowSubLine(lead: project, text: "No tool running")
    }

    /// "pnpm test" for "Bash pnpm test", nil with no open tool call.
    var tool: String? {
        guard let tool = session.currentTool else { return nil }
        return tool.target.isEmpty ? tool.name : "\(tool.name) \(tool.target)"
    }

    /// The age column: "52 min"; an ended row "ended 6 min ago" since its last write.
    var ageCell: String {
        if session.state == .ended { return "ended \(lastWriteWords?.joined ?? "a while ago")" }
        return ageMs.map(ActivityFormat.span) ?? "–"
    }

    /// "6 min ago", "just now", split as the panel's stats row shows it.
    var lastWriteWords: (figure: String, unit: String, joined: String)? {
        guard let ms = lastWriteAgoMs else { return nil }
        let recent = ActivityFormat.recent(ms)
        if recent == ActivityFormat.justNow { return (recent, "", recent) }
        return (recent, "ago", "\(recent) ago")
    }

    // MARK: Panel

    /// "Session · waiting for you · Claude Code".
    var panelSubLine: String { "Session · \(stateWord.lowercased()) · \(cliName)" }

    /// The sentence under the title: the waiting note (RD64), or the unmeasurable sentence.
    var prose: String? {
        if isWaiting && !isStopping { return Self.answerNote }
        return unmeasurableReason
    }

    static let answerNote = "Answer in the terminal. SpaceVibe only shows that it is waiting."

    /// Age, Cost, and Last write (Ended for an ended session), each a figure and its unit.
    var stats: [PanelStat] {
        let age = ageMs.map { ActivityFormat.figureAndUnit(ActivityFormat.span($0)) } ?? (figure: "–", unit: "")
        let cost = session.cost.map { PanelStat(label: "Cost", figure: NumberWording.money($0.usd), unit: "estimate") }
            ?? PanelStat(label: "Cost", figure: "–", unit: "")
        let last = lastWriteWords.map { (figure: $0.figure, unit: $0.unit) } ?? (figure: "–", unit: "")
        return [PanelStat(label: "Age", figure: age.figure, unit: age.unit), cost,
                PanelStat(label: session.state == .ended ? "Ended" : "Last write", figure: last.figure, unit: last.unit)]
    }

    /// Why a session has no cost, as the core said it (the Cost figure's tooltip).
    var costNote: String? { session.cost == nil ? (session.costNote ?? "No token usage is logged for this session") : nil }

    /// The State fact's badge, and for a running session the core's sentence beside it.
    var badge: (label: String, tone: ToneBadge.Tone, icon: FrameIcon?) {
        if isStopping { return ("Stopping", .grey, nil) }
        switch session.state {
        case .running: return ("Running", .green, nil)
        case .waiting: return ("Waiting for you", .amber, .chatCircleDots)
        case .idle: return ("Idle", .grey, nil)
        case .ended: return ("Ended", .grey, nil)
        case .unmeasurable: return ("Unmeasurable", .grey, .question)
        }
    }

    var badgeNote: String? {
        guard session.state == .running, !isStopping else { return nil }
        let text = session.stateReason.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    /// The Process fact: the pid, "Exited" once ended.
    var process: String { isLive ? String(session.pid) : "Exited" }

    /// What the Current tool section says without a call to show.
    var noToolNote: String {
        session.state == .unmeasurable ? "Not known while the session cannot be read." : "None running."
    }

    /// The open call, while the session is live.
    var currentTool: CoreActivityTool? { session.state == .ended || session.state == .unmeasurable ? nil : session.currentTool }

    /// What VoiceOver reads for the row.
    var spoken: String { [session.title, cliName, stateWord, "pid \(session.pid)", unmeasurableReason].compactMap { $0 }.joined(separator: " · ") }

    /// The mock's order inside an agent: waiting, running, idle, ended, unmeasurable.
    var rank: Int {
        switch session.state {
        case .waiting: 0
        case .running: 1
        case .idle: 2
        case .ended: 3
        case .unmeasurable: 4
        }
    }
}

/// The rows of one agent (RD-R10: Activity is grouped by agent at any agent count).
struct ActivitySessionGroup: Identifiable, Equatable, Sendable {
    let cli: CLIIdentity
    let rows: [ActivitySessionRow]

    var id: String { cli.id }

    /// The head's caption, state by state in the list's order: "1 waiting · 1 running · 1 idle · 1 ended".
    var caption: String {
        let order = ["Waiting for you", "Running", "Stopping", "Idle", "Ended", "Unmeasurable"]
        return order.compactMap { word -> String? in
            let n = rows.filter { $0.stateWord == word }.count
            guard n > 0 else { return nil }
            return "\(NumberWording.count(n)) \(word == "Waiting for you" ? "waiting" : word.lowercased())"
        }.joined(separator: " · ")
    }
}

/// One failed command or Hook as the Failures list shows it (the mock's `frow` and `fdetail`). Reuses `ActivityFailureItem`
/// for its id, its dismissal key and the cut-title rule.
struct ActivityFailureRow: Identifiable, Equatable, Sendable {
    let item: ActivityFailureItem
    let cliName: String
    let now: Date
    let calendar: Calendar

    init(_ failure: CoreActivityFailure, cliName: String, now: Date, calendar: Calendar) {
        item = ActivityFailureItem(failure: failure)
        self.cliName = cliName
        self.now = now
        self.calendar = calendar
    }

    var id: String { item.id }
    var failure: CoreActivityFailure { item.failure }
    var isHook: Bool { failure.kind == .hook }
    /// A Hook is named by the script it runs (RD-R17, `HookLabel`); a command by itself.
    var title: String { isHook ? HookLabel.of(failure.title) : failure.title }
    /// "exit 1", or "no exit code".
    var exitText: String { failure.exit.map { "exit \($0)" } ?? "no exit code" }
    var countText: String { NumberWording.plural(failure.count, "time") }

    /// The core's reason, nil when it gave none (or only white space).
    var reason: String? {
        let text = failure.reason.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : failure.reason
    }

    /// "payments-web +2": the first project and how many more.
    var projectsLead: String? {
        guard let first = failure.projects.first else { return nil }
        return failure.projects.count > 1 ? "\(first) +\(NumberWording.count(failure.projects.count - 1))" : first
    }

    var subLine: RowSubLine { RowSubLine(lead: projectsLead, text: reason) }

    /// "Failed command · exit 1 · Claude Code", "Failed Hook · PostToolUse · exit 127 · Claude Code".
    var panelSubLine: String {
        if isHook { return ["Failed Hook", failure.hook?.event, exitText, cliName].compactMap { $0 }.joined(separator: " · ") }
        return "Failed command · \(exitText) · \(cliName)"
    }

    /// Failed N times, Sessions, Last (how long ago it last failed).
    var stats: [PanelStat] {
        var last = PanelStat(label: "Last", figure: "–", unit: "")
        if let at = ActivityFormat.date(failure.last) {
            let ms = max(0, now.timeIntervalSince(at) * 1000)
            if ms < 24 * 3_600_000 {
                let words = ActivityFormat.figureAndUnit(ActivityFormat.span(ms))
                last = PanelStat(label: "Last", figure: words.figure, unit: "\(words.unit) ago".trimmingCharacters(in: .whitespaces))
            } else {
                last = PanelStat(label: "Last", figure: DayWording.lastRan(daysAgo: ActivityPageData.daysAgo(failure.last, now: now, calendar: calendar)), unit: "")
            }
        }
        return [PanelStat(label: "Failed", figure: NumberWording.count(failure.count), unit: failure.count == 1 ? "time" : "times"),
                PanelStat(label: "Sessions", figure: NumberWording.count(failure.sessions), unit: ""), last]
    }

    /// When the same command passed again after it failed ("14:22 today"); nil when it has not.
    var passedAgain: String? {
        guard let pass = failure.laterPass, let at = ActivityFormat.date(pass) else { return nil }
        let clock = ActivityFormat.clock(pass, now: now)
        return calendar.isDate(at, inSameDayAs: now) ? "\(clock) today" : clock
    }

    var facts: [PanelFact] {
        [
            reason.map { PanelFact(label: "Reason", value: $0, wraps: true) },
            failure.projects.isEmpty ? nil : PanelFact(label: "Projects", value: failure.projects.joined(separator: ", "), wraps: true),
        ].compactMap { $0 }
    }

    var spoken: String {
        ([title, cliName, "failed \(countText)", exitText] + [reason].compactMap { $0 }).joined(separator: ", ")
    }
}

/// The failures of one agent.
struct ActivityFailureGroup: Identifiable, Equatable, Sendable {
    let cli: CLIIdentity
    let rows: [ActivityFailureRow]

    var id: String { cli.id }

    /// "4 commands"; "3 failures" when a Hook is among them.
    var caption: String {
        rows.contains(where: \.isHook) ? NumberWording.plural(rows.count, "failure") : NumberWording.plural(rows.count, "command")
    }
}

/// A figure tile of the hero row: nil `value` draws the pending block.
struct ActivityTile: Equatable, Sendable {
    let icon: FrameIcon
    let label: String
    let value: String?
    let unit: String
    let sub: String
}

/// The hero (`heroTile`): the waiting count when a session waits (RD-R2), else the running count, the same figure the
/// sidebar shows.
struct ActivityHero: Equatable, Sendable {
    let value: String?
    let label: String
    let unit: String
    let sub: String
    var tone: FigureTone = .plain
}

/// Everything the Activity page draws, derived once from `ActivityPageInput` (plan AR3: pure, page state is an input, the
/// store is never written).
struct ActivityPageData: Sendable {
    let input: ActivityPageInput
    let phase: ActivityPhase
    let groups: [ActivitySessionGroup]
    /// Every session of a shown agent, the search aside: the hero, the tiles and the pills count these.
    let everySession: [ActivitySessionRow]
    let failureGroups: [ActivityFailureGroup]
    /// Every failure not dismissed, the search aside.
    let failureCount: Int
    /// The search hides every row of the tab showing while it has some: "No sessions match" with Clear Search.
    let isSearchMiss: Bool

    init(_ input: ActivityPageInput) {
        self.input = input
        switch (input.hasReport, input.source) {
        case (true, .failed(let reason)): phase = .ready(staleReason: reason)
        case (true, _): phase = .ready(staleReason: nil)
        case (false, .failed(let reason)): phase = .unreadable(reason)
        case (false, _): phase = .reading
        }
        let names = Dictionary(input.clis.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let shown = Set(input.clis.map(\.id))

        let everyRow = input.sessions.compactMap { session -> ActivitySessionRow? in
            let cliID = input.sessionCLIs[session.id] ?? session.cli.rawValue
            guard shown.contains(cliID) else { return nil }
            let row = ActivitySessionRow(session, cliID: cliID, cliName: names[cliID] ?? session.cli.label, elapsedMs: input.elapsedMs)
            return input.stopping.contains(row.id)
                ? ActivitySessionRow(session, cliID: cliID, cliName: row.cliName, elapsedMs: input.elapsedMs, isStopping: true) : row
        }
        everySession = everyRow
        let rows = input.query.filter(everyRow) { row in
            [row.session.title, row.session.project, row.cliName, row.session.currentTool?.name, row.session.currentTool?.target]
        }
        groups = input.clis.compactMap { cli in
            let mine = rows.enumerated().filter { $0.element.cliID == cli.id }
                .sorted { ($0.element.rank, $0.offset) < ($1.element.rank, $1.offset) }.map(\.element)
            return mine.isEmpty ? nil : ActivitySessionGroup(cli: CLIIdentity(id: cli.id, name: cli.name), rows: mine)
        }

        let everyFailure = input.failures.enumerated()
            .filter { shown.contains($0.element.cli.rawValue) }
            .map { (offset: $0.offset, row: ActivityFailureRow($0.element, cliName: names[$0.element.cli.rawValue] ?? $0.element.cli.label,
                                                               now: input.now, calendar: input.calendar)) }
            .filter { !input.dismissed.contains($0.row.item.dismissKey) }
            .sorted { ($0.row.failure.count, -$0.offset) > ($1.row.failure.count, -$1.offset) }
            .map(\.row)
        failureCount = everyFailure.count
        let failures = input.query.filter(everyFailure) { row in
            [row.title, row.failure.title, row.failure.reason, row.cliName] + row.failure.projects
        }
        failureGroups = input.clis.compactMap { cli in
            let mine = failures.filter { $0.failure.cli.rawValue == cli.id }
            return mine.isEmpty ? nil : ActivityFailureGroup(cli: CLIIdentity(id: cli.id, name: cli.name), rows: mine)
        }
        let hidden = switch input.tab {
        case .sessions: groups.isEmpty && !everyRow.isEmpty
        case .failures: failures.isEmpty && !everyFailure.isEmpty
        }
        isSearchMiss = !input.query.isEmpty && hidden
    }

    /// No reading to show yet (the first read, or it failed with nothing read before).
    var isReading: Bool {
        if case .ready = phase { return false }
        return true
    }

    /// The last refresh failed and the last reading is kept (notshown.md: "Not updating", Stop disabled).
    var isStale: Bool {
        if case .ready(let reason) = phase { return reason != nil }
        return false
    }

    /// What the header's search finds on the tab showing.
    var searchItems: String { input.tab == .sessions ? "sessions" : "failures" }

    // MARK: Hero row

    private var live: [ActivitySessionRow] { everySession.filter(\.isLive) }
    private var waiting: [ActivitySessionRow] { everySession.filter { $0.session.state == .waiting } }
    private var running: [ActivitySessionRow] { everySession.filter { $0.session.state == .running } }

    /// The hero (RD-R2): its figure is the sidebar's `PageFigure`; nil once the read failed with nothing to show.
    var hero: ActivityHero? {
        switch input.figure {
        case .pending:
            return ActivityHero(value: nil, label: "Running", unit: "", sub: "Reading sessions")
        case .count(let n, _):
            if !waiting.isEmpty {
                let first = waiting[0].session.title
                return ActivityHero(value: NumberWording.count(n), label: "Waiting for you", unit: n == 1 ? "session" : "sessions",
                                    sub: waiting.count == 1 ? first : "\(first) and \(NumberWording.count(waiting.count - 1)) more", tone: .amber)
            }
            return ActivityHero(value: NumberWording.count(n), label: "Running", unit: n == 1 ? "session" : "sessions",
                                sub: "Nothing is waiting for you")
        case .failed, .unmeasurable, .notMeasured, .percentLeft, .bytes:
            return nil
        }
    }

    /// No session of a shown agent at all: the hero stands alone (the mock's `activity-empty`).
    var isEmpty: Bool { !isReading && everySession.isEmpty }

    /// The three tiles: the hero's complement (Running, or Waiting for you), Live sessions and Failures. None while nothing
    /// runs; pending blocks while the first read runs.
    var tiles: [ActivityTile] {
        if isReading {
            return [ActivityTile(icon: .chatCircleDots, label: "Waiting for you", value: nil, unit: "", sub: "Reading"),
                    ActivityTile(icon: .terminalWindow, label: "Live sessions", value: nil, unit: "", sub: "Reading"),
                    ActivityTile(icon: .warning, label: "Failures", value: nil, unit: "", sub: "Reading")]
        }
        guard !isEmpty else { return [] }
        let first: ActivityTile
        if waiting.isEmpty {
            first = ActivityTile(icon: .chatCircleDots, label: "Waiting for you", value: "0", unit: "sessions", sub: "Nothing waiting")
        } else {
            let where_ = running.first.map { $0.hasProject ? "In \($0.project)" : $0.session.title } ?? "None running"
            first = ActivityTile(icon: .circleNotch, label: "Running", value: NumberWording.count(running.count),
                                 unit: running.count == 1 ? "session" : "sessions", sub: where_)
        }
        let agents = Set(live.map(\.cliID)).count
        return [
            first,
            ActivityTile(icon: .terminalWindow, label: "Live sessions", value: NumberWording.count(live.count),
                         unit: live.count == 1 ? "session" : "sessions", sub: "In \(NumberWording.plural(agents, "agent"))"),
            ActivityTile(icon: .warning, label: "Failures", value: NumberWording.count(failureCount),
                         unit: failureCount == 1 ? "command" : "commands", sub: Self.capLine),
        ]
    }

    /// The core keeps the newest 200 failures (activity.md).
    static let capLine = "Latest 200 kept"
    static let capFoot = "Failures come from logs written in the last 14 days, newest first, and the list ends at 200"

    // MARK: List card

    /// The pills' counts: every session of a shown agent, every failure not dismissed.
    var sessionCount: Int { everySession.count }

    /// The card head's right end: "4 live · 1 ended · Updating live" on Sessions, "Latest 200 kept · Updating live" on
    /// Failures; "Not updating" while the last refresh failed.
    var headCaption: String {
        let liveWord = isStale ? "Not updating" : "Updating live"
        switch input.tab {
        case .sessions:
            guard !everySession.isEmpty else { return liveWord }
            let ended = everySession.count - live.count
            return "\(NumberWording.count(live.count)) live · \(NumberWording.count(ended)) ended · \(liveWord)"
        case .failures:
            return "\(Self.capLine) · \(liveWord)"
        }
    }

    /// The foot of the Sessions list: the shown agents whose sessions SpaceVibe cannot read yet, from the registry.
    var unsupportedFoot: String? {
        let names = input.clis.filter { !$0.supports.logs }.map(\.name)
        guard !names.isEmpty else { return nil }
        return "\(CLINames.sentence(names)): not supported yet"
    }

    // MARK: Sessions

    var sessionRows: [ActivitySessionRow] { groups.flatMap(\.rows) }
    var failures: [ActivityFailureRow] { failureGroups.flatMap(\.rows) }

    /// The rows in the order the arrow keys walk them, for the tab showing.
    var visibleIDs: [String] {
        switch input.tab {
        case .sessions: sessionRows.map(\.id)
        case .failures: failures.map(\.id)
        }
    }

    /// Stop may be offered: the reading is live (notshown.md: a stale reading disables Stop, which needs a live lookup).
    func canStop(_ row: ActivitySessionRow) -> Bool { row.canStop && !isStale && !row.isStopping }

    /// The rows a checkbox ticks: shown, live and stoppable (RD40: checkboxes exist because Stop is a bulk action).
    var stoppableIDs: [String] { sessionRows.filter(canStop).map(\.id) }

    /// The row Space ticks: the selected session while Sessions shows it and it can be stopped, as its checkbox would.
    func spaceTicks(_ selection: String?) -> String? {
        guard input.tab == .sessions, let selection, stoppableIDs.contains(selection) else { return nil }
        return selection
    }

    /// The ticked rows Stop takes: only the ones shown and stoppable, so a tick hidden by the search never stops a session.
    var picks: [ActivitySessionRow] { sessionRows.filter { canStop($0) && input.ticked.contains($0.id) } }

    /// The header's button: Select, or Done in select mode (notshown.md); only on Sessions with a row to tick.
    var selectTitle: String { input.isSelecting ? "Done" : FrameHeaderButton.selectTitle }
    var canSelect: Bool { input.tab == .sessions && (input.isSelecting || !stoppableIDs.isEmpty) }

    /// The select-mode panel's button: `Stop 2…`; the ellipsis stays, because a confirmation follows.
    var stopPicksTitle: String { "Stop \(NumberWording.count(picks.count))…" }

    var selectedSession: ActivitySessionRow? {
        guard input.tab == .sessions, let id = input.selection else { return nil }
        return sessionRows.first { $0.id == id }
    }

    var selectedFailure: ActivityFailureRow? {
        guard input.tab == .failures, let id = input.selection else { return nil }
        return failures.first { $0.id == id }
    }

    /// The live cost the panel names: the estimates of the live sessions, and how many of them are priced.
    var liveCost: (total: String, note: String) {
        let priced = live.compactMap(\.session.cost)
        return (NumberWording.money(priced.reduce(0) { $0 + $1.usd }), "\(NumberWording.count(priced.count)) of \(NumberWording.count(live.count)) priced")
    }

    // MARK: Stop

    /// The confirmation's wording for exactly these sessions (the dialog lists what was clicked or ticked).
    static func stopText(_ rows: [ActivitySessionRow]) -> StopAlertText {
        StopAlertText(sessions: rows.map { StopAlertText.Session(title: $0.session.title, pid: Int32(clamping: $0.session.pid), cli: $0.cliName) })
    }

    /// The toast after the core said the one session exited: no Undo (GLOSSARY Stop).
    static func stoppedLabel(_ rows: [ActivitySessionRow]) -> String {
        rows.count == 1
            ? "Stopped \(ActivityStopAnswer.quoted(rows[0].session.title)). SIGTERM sent to pid \(rows[0].session.pid). This can’t be undone."
            : "Stopped \(NumberWording.plural(rows.count, "session")). This can’t be undone."
    }

    /// The sentence when some of several Stops did not end their session: which pids stopped and which did not, then the
    /// first reason ("Stopped 1 of 2 sessions: pid 48211. Not stopped: pid 47990. <reason>"). Nil when every one stopped.
    static func partialStop(stopped: [Int], refused: [(pid: Int, reason: String)]) -> String? {
        guard let first = refused.first else { return nil }
        let total = stopped.count + refused.count
        let head = "Stopped \(NumberWording.count(stopped.count)) of \(NumberWording.plural(total, "session"))"
        let done = stopped.isEmpty ? "" : ": " + CLINames.sentence(stopped.map { "pid \($0)" })
        let notStopped = CLINames.sentence(refused.map { "pid \($0.pid)" })
        let why = refused.count > 1 ? "pid \(first.pid): \(first.reason)" : first.reason
        return "\(head)\(done). Not stopped: \(notStopped). \(why)"
    }

    // MARK: Dates

    /// Whole calendar days from an ISO time to `now`; nil when it cannot be read.
    static func daysAgo(_ iso: String?, now: Date, calendar: Calendar) -> Int? {
        guard let at = ActivityFormat.date(iso) else { return nil }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: at), to: calendar.startOfDay(for: now)).day
    }
}
