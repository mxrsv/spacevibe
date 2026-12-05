import Foundation

/// The Hooks page's filter pills (`pill('All · 9')`, `pill('Dead · 2')`, `pill('With errors · 2')`, `pill('Never ran · 1')`,
/// the dark mock's `src/pages/hooks.mjs`).
enum HooksFilter: CaseIterable, Hashable, Sendable {
    case all, dead, errors, neverRan

    var title: String {
        switch self {
        case .all: "All"
        case .dead: "Dead"
        case .errors: "With errors"
        case .neverRan: "Never ran"
        }
    }

    func keeps(_ row: HooksListRow) -> Bool {
        switch self {
        case .all: true
        case .dead: row.status == .dead
        case .errors: row.isFailing
        case .neverRan: row.status == .neverRan
        }
    }
}

/// The Hooks page's view state (AR3: page state, never in the store): the pill, the agent picked in `All agents`, select mode
/// and its ticks. A filter change clears the ticks.
struct HooksViewState: Equatable, Sendable {
    var filter: HooksFilter = .all
    /// A registry id; nil is All agents.
    var cli: String?
    var isSelecting = false
    var ticked: Set<String> = []

    func filtering(_ next: HooksFilter) -> HooksViewState {
        HooksViewState(filter: next, cli: cli, isSelecting: isSelecting, ticked: next == filter ? ticked : [])
    }

    func filtering(cli next: String?) -> HooksViewState {
        HooksViewState(filter: filter, cli: next, isSelecting: isSelecting, ticked: next == cli ? ticked : [])
    }

    func toggling(_ id: String) -> HooksViewState {
        HooksViewState(filter: filter, cli: cli, isSelecting: isSelecting, ticked: ticked.symmetricDifference([id]))
    }

    /// Select mode on or off; leaving it drops every tick.
    func selecting(_ on: Bool) -> HooksViewState {
        HooksViewState(filter: filter, cli: cli, isSelecting: on, ticked: on ? ticked : [])
    }
}

/// What the page draws: the first read, a failed read with nothing read before, no Hook at all, or the list.
enum HooksPhase: Equatable, Sendable {
    case loading
    case failed(String)
    case empty
    case normal
}

/// A row's runs as the core reports them: counted (a dead Hook keeps the runs its logs hold, inventory.md), not measurable
/// for its CLI (Codex logs no Hook runs: never 0), not known (its file could not be read), or still being counted.
enum HooksRuns: Equatable, Sendable {
    case count(Int)
    case unmeasurable
    case unknown
    case pending
}

/// One row of the Hooks list: one CLI's members of a `loadout.rows` hook key (RD46: one CLI per row; `FrameRow.rows(from:)`
/// splits a key two CLIs hold).
struct HooksListRow: Identifiable, Equatable, Sendable {
    /// Why the page writes nothing for this row (Hooks are written only into Claude Code, mutations.md).
    enum ReadOnly: Equatable, Sendable {
        /// Under `<project>/.claude`: the project's folder name.
        case project(String)
        /// Owned by a plugin.
        case plugin
        /// Held by Codex or another CLI only: SpaceVibe writes Hooks only into Claude Code.
        case notClaudeCode
    }

    let row: FrameRow
    /// The script it runs (`HookLabel`, RD-R17), the same on every surface.
    let label: String
    let command: String
    /// The event as its CLI names it, and its lifecycle stage (the group it sits in).
    let event: String
    let stage: String
    let matcher: String?
    /// The registry id of the CLI that holds it.
    let cli: String
    let status: ItemStatus
    let runs: HooksRuns
    /// Errors in the last 7 days over the CLIs that count them (RB-E5); nil when no CLI sent its week: unknown, never 0.
    let errorsLastWeek: Int?
    let readOnly: ReadOnly?
    /// The Claude Code members a removal takes (`loadout.removeMany` member ids).
    let removalIDs: [String]
    /// The settings files it lives in, with `~` for the home folder.
    let files: [String]

    var id: String { row.id }
    var isWritable: Bool { readOnly == nil && !removalIDs.isEmpty }
    var isDead: Bool { status == .dead }
    var isNeverRan: Bool { status == .neverRan }
    /// Errors in the last 7 days (inventory.md: "failing").
    var isFailing: Bool { (errorsLastWeek ?? 0) > 0 }
    /// Zero runs counted: the dimmed row.
    var isIdle: Bool { runs == .count(0) }
    var isProject: Bool { if case .project = readOnly { true } else { false } }
}

/// The rows of one event, in firing order (`li.grp` with `.g-t` and `.g-c`).
struct HooksEventGroup: Identifiable, Equatable, Sendable {
    let event: String
    let rows: [HooksListRow]
    var id: String { event }
}

/// The hero row's figures (`heroTile(dead, 'Dead', …)`, then With errors, Never ran, Total). Nil is pending: the hero and
/// the three tiles wait for the scan, which judges dead, never ran and failing alike.
struct HooksFigures: Equatable, Sendable {
    var dead: Int?
    /// Hooks with errors in the last 7 days; nil while pending.
    var failing: Int?
    /// No row has a 7-day count (a core that sends none, or only CLIs that log no runs): With errors is unknown, not 0.
    var failingUnknown = false
    var neverRan: Int?
    /// Never ran rows that are all project hooks (the mock's "Project hook").
    var neverRanAllProject = false
    var total: Int?
    /// Per agent: its first name and its Hook count ("8 Claude · 1 Codex"), registry order, agents with Hooks only.
    var perAgent: [AgentCount] = []

    struct AgentCount: Equatable, Sendable {
        let name: String
        let count: Int
    }

    /// "8 Claude · 1 Codex".
    var perAgentLine: String {
        perAgent.map { "\(NumberWording.count($0.count)) \($0.name)" }.joined(separator: " · ")
    }
}

/// Everything the Hooks page shows (PT-R4; the dark mock's `src/pages/hooks.mjs`, mock S36 to S49, S70, D17, D42), from the
/// store's world and the page's view state. Pure, so the tests check what each state shows, that the hero equals the
/// sidebar, which actions each row offers and which rows a removal takes.
struct HooksListModel: Sendable {
    static let listTitle = "All hooks · by event"
    static let listCaption = "Runs · errors"
    static let emptyTitle = "No hooks yet"
    static let emptyText = "A hook is a command an agent runs on an event. SpaceVibe shows and removes hooks but never runs them."

    let phase: HooksPhase
    /// The usage scan runs: no row is judged yet (dead, never ran and failing need the runs).
    let isScanning: Bool
    /// A later `loadout.rows` failed: the rows are the last reading.
    var isStale = false
    let view: HooksViewState
    let figures: HooksFigures
    /// Every Hook row in the agent scope, in firing order (the pills count these).
    let inScope: [HooksListRow]
    /// Every Hook row, unfiltered.
    let all: [HooksListRow]
    /// The rows shown: scope, pill and search applied, grouped by event in firing order.
    let groups: [HooksEventGroup]
    /// The shown agents in registry order.
    let clis: [CoreRegistryCLI]
    /// Shown agents whose Hook files could not be read: the banner names them.
    let unreadable: [CoreRegistryCLI]
    /// The list foot: shown agents without Hooks ("… hooks not supported yet", mock S38), nil when every one has them.
    let notSupportedLine: String?
    /// The `All agents` menu's lines: every shown agent, one without Hooks disabled.
    let cliOptions: [CLIMenuEntries.Option]
    /// Findings the owner kept (Keep, RD26): their rows offer Stop Keeping.
    let kept: Set<String>
    let query: FrameSearchQuery

    var visible: [HooksListRow] { groups.flatMap(\.rows) }

    /// The row the page selects on opening: the first dead Hook shown (mock S70), else the first row.
    var openingOrder: [String] {
        let ids = visible.map(\.id)
        guard let dead = visible.first(where: \.isDead)?.id else { return ids }
        return [dead] + ids.filter { $0 != dead }
    }

    /// A pill's count ("Dead · 2"); none while the scan judges the rows.
    func count(_ filter: HooksFilter) -> Int? {
        guard phase == .normal, !isScanning else { return nil }
        return inScope.filter(filter.keeps).count
    }

    /// The panel's lists when nothing is selected (`idle`): Dead, Errored in the last 7 days, Never ran, in the agent scope.
    var deadRows: [HooksListRow] { inScope.filter(\.isDead) }
    var failingRows: [HooksListRow] { inScope.filter(\.isFailing) }
    var neverRanRows: [HooksListRow] { inScope.filter(\.isNeverRan) }
    /// `Remove All Dead`: the dead rows the page may write.
    var removableDead: [HooksListRow] { deadRows.filter(\.isWritable) }

    /// The pills' line when the pill and the agent pick leave no row (the search's miss is `isSearchMiss`).
    var noMatch: String? {
        guard phase == .normal, !isScanning, visible.isEmpty, query.isEmpty else { return nil }
        let who = view.cli.flatMap { id in clis.first { $0.id == id }?.name }
        let hooks = who.map { "\($0) hook" } ?? "hook"
        switch view.filter {
        case .all: return who.map { "\($0) has no hooks." }
        case .dead: return "No \(hooks) is dead."
        case .errors: return "No \(hooks) had errors in the last 7 days."
        case .neverRan: return "Every \(hooks) ran in the logs read."
        }
    }

    /// The search hides every row the filters would show: "No hooks match" with Clear Search.
    var isSearchMiss: Bool { phase == .normal && !isScanning && !query.isEmpty && visible.isEmpty }

    /// Select mode can start once the rows are judged and one of them may be written.
    var canSelect: Bool { phase == .normal && !isScanning && all.contains(where: \.isWritable) }
    /// The rows a tick may hold: shown and writable.
    var tickable: Set<String> { Set(visible.filter(\.isWritable).map(\.id)) }
    /// The rows the review removes: ticked, shown and writable. A tick the filter hides never removes a row.
    var removal: [HooksListRow] { visible.filter { view.ticked.contains($0.id) && $0.isWritable } }

    func row(_ id: String?) -> HooksListRow? { id.flatMap { id in all.first { $0.id == id } } }

    /// The agent that holds a row, for its tile and sentences; nil for an id the registry no longer lists.
    func holder(of row: HooksListRow) -> CoreRegistryCLI? { clis.first { $0.id == row.cli } }

    /// The row Space ticks in select mode: the selected one while it is shown and writable.
    func spaceTicks(_ selection: String?) -> String? {
        guard view.isSelecting else { return nil }
        return visible.first { $0.id == selection && $0.isWritable }?.id
    }

    // MARK: Building

    @MainActor
    static func from(_ store: FrameStore, view: HooksViewState, query: FrameSearchQuery = FrameSearchQuery(""),
                     now: Date = Date()) -> HooksListModel {
        var failure: String?
        var stale = false
        if case .failed(let message) = store.states[.loadout] {
            failure = message
            stale = store.snapshot.loadout != nil
        }
        var list = HooksListModel(world: store.world(now: now), loading: store.loading, failed: store.failedEmpty, failure: failure,
                                  view: view, query: query)
        list.isStale = stale
        return list
    }

    init(world: FrameWorld, loading: Set<FrameSource>, failed: Set<FrameSource>, failure: String?, view: HooksViewState,
         query: FrameSearchQuery = FrameSearchQuery("")) {
        self.query = query
        let snapshot = world.snapshot
        let registry = world.clis.map(\.id)
        let order = HooksLifecycle.firingOrder(snapshot.loadout?.events ?? [:], registry: registry)
        let rows = world.rows(.hook)
        // The same 7-day count Inbox's failing Hook reads (RD26).
        let errors = snapshot.loadout.map(FindingFacts.hookErrorsLastWeek(in:)) ?? [:]
        let built = rows.map { Self.listRow($0, errorsLastWeek: errors[$0.id]) }
        // Firing order; inside an event the core's order stays (stable sort).
        let all = built.enumerated().sorted { a, b in
            let (ra, rb) = (HooksLifecycle.rank(a.element.stage, in: order), HooksLifecycle.rank(b.element.stage, in: order))
            return ra != rb ? ra < rb : a.offset < b.offset
        }.map(\.element)
        self.all = all
        self.view = view
        kept = world.facts.findings.kept
        clis = world.clis

        let scanning = snapshot.loadout?.usage == .scanning
        isScanning = scanning
        if snapshot.loadout == nil {
            phase = failed.contains(.loadout) ? .failed(failure ?? "Hooks could not be read.") : .loading
        } else {
            phase = rows.isEmpty ? .empty : .normal
        }

        let scope = world.shownScope(view.cli)
        let inScope = all.filter { row in scope.map { row.cli == $0 } ?? true }
        self.inScope = inScope
        let shown = inScope.filter { (scanning || view.filter.keeps($0)) && query.matches($0.row.searchFields + [$0.label, $0.command]) }
        let events = shown.reduce(into: [String]()) { names, row in if !names.contains(row.stage) { names.append(row.stage) } }
        groups = events.map { event in HooksEventGroup(event: event, rows: shown.filter { $0.stage == event }) }

        // The hero is the sidebar's figure (AR3): pending while the scan runs.
        var figures = HooksFigures()
        if phase == .normal || phase == .empty {
            figures.total = all.count
            figures.perAgent = world.clis.compactMap { cli in
                let n = all.filter { $0.cli == cli.id }.count
                return n > 0 ? HooksFigures.AgentCount(name: Self.firstName(cli.name), count: n) : nil
            }
        }
        if case .count(let dead, _) = world.figure(for: .hooks, loading: loading, failed: failed) {
            figures.dead = dead
            figures.failing = all.filter(\.isFailing).count
            figures.failingUnknown = !all.isEmpty && all.allSatisfy { $0.errorsLastWeek == nil }
            let never = all.filter(\.isNeverRan)
            figures.neverRan = never.count
            figures.neverRanAllProject = !never.isEmpty && never.allSatisfy(\.isProject)
        }
        self.figures = figures

        let hookCLIs = world.clis.filter(\.supports.hook)
        unreadable = hookCLIs.filter { cli in rows.contains { $0.cell(cli.id) == .unknown } }
        let unsupported = world.clis.filter { !$0.supports.hook }.map(\.name)
        notSupportedLine = unsupported.isEmpty ? nil : "\(CLINames.sentence(unsupported)): hooks not supported yet"
        cliOptions = world.clis.map { CLIMenuEntries.Option(cli: CLIIdentity(id: $0.id, name: $0.name), isSupported: $0.supports.hook) }
    }

    // MARK: Rows

    /// `errorsLastWeek` is the row's entry of `FindingFacts.hookErrorsLastWeek(in:)`: nil when no CLI sent its week.
    static func listRow(_ row: FrameRow, errorsLastWeek: Int?) -> HooksListRow {
        let first = row.hooks.first
        let event = first?.event ?? ""
        let cli = first?.cli.rawValue ?? ""
        let readOnly: HooksListRow.ReadOnly? = row.isProject ? .project(Self.projectName(row.project))
            : row.isPlugin ? .plugin
            : row.isHookSpaceVibeDoesNotWrite ? .notClaudeCode : nil
        let files = Set(row.hooks.map(\.file)).sorted().map { ($0 as NSString).abbreviatingWithTildeInPath }
        return HooksListRow(
            row: row, label: row.name, command: first?.command ?? "", event: event, stage: HooksLifecycle.stage(of: event, cli: cli),
            matcher: first?.matcher.flatMap { $0.isEmpty ? nil : $0 }, cli: cli, status: row.status, runs: runs(row),
            errorsLastWeek: errorsLastWeek, readOnly: readOnly,
            removalIDs: readOnly == nil ? row.membersOfWritableCLIs.filter(row.writableMembers.contains) : [], files: files)
    }

    static func runs(_ row: FrameRow) -> HooksRuns {
        let counted = row.cells.values.compactMap(\.count)
        if !counted.isEmpty { return .count(counted.reduce(0, +)) }
        if row.cells.values.contains(.scanning) { return .pending }
        if row.cells.values.contains(where: { if case .unmeasurable = $0 { true } else { false } }) { return .unmeasurable }
        return .unknown
    }

    /// The project's folder name, as the row and the panel name it.
    static func projectName(_ project: String?) -> String {
        guard let project, !project.isEmpty else { return "project" }
        return (project as NSString).lastPathComponent
    }

    /// "Claude" for Claude Code, the tile's short agent name.
    static func firstName(_ name: String) -> String { name.split(separator: " ").first.map(String.init) ?? name }
}

/// A Hook row's spoken label, pure for the tests: "notify.sh, Stop, Claude Code, dead".
enum HooksRowWording {
    static func spoken(_ row: HooksListRow, cli: String?) -> String {
        var parts = [row.label, row.stage] + (cli.map { [$0] } ?? [])
        if let matcher = row.matcher { parts.append("matcher \(matcher)") }
        switch row.runs {
        case .count(let n): parts.append(NumberWording.plural(n, "run"))
        case .unmeasurable: parts.append("runs unmeasurable")
        case .unknown: parts.append("runs unknown")
        case .pending: parts.append("counting runs")
        }
        if let errors = row.errorsLastWeek, errors > 0 { parts.append("\(NumberWording.plural(errors, "error")) in 7 days") }
        if row.isDead { parts.append("dead, script missing") }
        if row.isProject { parts.append("project hook, read-only") }
        return parts.joined(separator: ", ")
    }
}
