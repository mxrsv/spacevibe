import Foundation

/// The filter pills of Skills and Subagents (mock D2, S11: `All · N`, `In use · N`, `Never used · N`, `Worth adding · N`;
/// Subagents: `Never ran · N`, `In one agent only · N`). `EquipKind.filters` names the four a page shows.
enum EquipFilter: String, CaseIterable, Sendable {
    case all, inUse, neverRan, worthAdding, oneAgentOnly

    func title(_ kind: EquipKind) -> String {
        switch self {
        case .all: "All"
        case .inUse: "In use"
        case .neverRan: kind.neverTitle
        case .worthAdding: "Worth adding"
        case .oneAgentOnly: "In one agent only"
        }
    }

    /// Whether the pill keeps `row`.
    func keeps(_ row: EquipListRow) -> Bool {
        switch self {
        case .all: true
        case .inUse: row.isInUse
        case .neverRan: row.isNeverRan
        case .worthAdding: row.isWorthAdding
        case .oneAgentOnly: row.isOneAgentOnly
        }
    }
}

/// The page's own view state (AR3): never in the store. Nothing is ticked at first (RD41); select mode is off (mock S32).
struct EquipViewState: Equatable, Sendable {
    var filter: EquipFilter = .all
    /// The `All agents` menu's pick: nil is every shown CLI.
    var cli: String?
    var ticked: Set<String> = []
    /// Select mode (mock S32): the checkbox column, the header's `Done`, the panel's removal review.
    var isSelecting = false

    /// Another filter or CLI clears the ticks: a tick on a row the filter hides would never be seen (the mock's `flt`, `cflt`).
    func filtering(_ filter: EquipFilter) -> EquipViewState { EquipViewState(filter: filter, cli: cli, isSelecting: isSelecting) }
    func scoping(_ cli: String?) -> EquipViewState { EquipViewState(filter: filter, cli: cli, isSelecting: isSelecting) }

    /// The header's `Select` / `Done`: leaving select mode drops every tick.
    func selecting(_ on: Bool) -> EquipViewState { EquipViewState(filter: filter, cli: cli, ticked: on ? ticked : [], isSelecting: on) }

    func toggling(_ id: String) -> EquipViewState {
        var next = self
        if next.ticked.contains(id) { next.ticked.remove(id) } else { next.ticked.insert(id) }
        return next
    }

    /// All of `ids` ticked, or none of them when all were.
    func togglingAll(_ ids: [String]) -> EquipViewState {
        var next = self
        if !ids.isEmpty, ids.allSatisfy(ticked.contains) { next.ticked.subtract(ids) } else { next.ticked.formUnion(ids) }
        return next
    }
}

/// One row of the ranked list as it is drawn (`rowAll`, mock D4, D7, S18: rank tile, name, agent strip, meter, count).
struct EquipListRow: Identifiable, Sendable {
    let row: FrameRow
    let readers: RowReaders
    /// One per shown CLI, in the fixed order: what each agent has, and what its panel action does (`EquipToggles.intent`).
    let toggles: [CLIToggleState]
    /// Sessions over the shown CLIs that have the kind.
    let total: Int
    /// A shown CLI's folder could not be read.
    let hasUnknown: Bool
    let isPending: Bool
    /// The place among the used rows, most sessions first (mock D5, D8, S23); nil for an idle, unknown or pending row.
    var rank: Int?
    /// The pinned CLIs this row is a Balance gap in (`FrameWorld.balanceGaps`): its "Worth adding" agents (mock S21, S31).
    var gapCLIs: [String] = []

    var id: String { row.id }
    var name: String { row.name }
    var isNeverRan: Bool { row.status == .neverRan }
    var isInUse: Bool { !isPending && total > 0 }
    var isWorthAdding: Bool { !gapCLIs.isEmpty }
    /// Installed in exactly one of two or more agents that have the kind: it can be copied (Subagents' "In one agent only").
    var isOneAgentOnly: Bool {
        let supporting = toggles.filter { if case .notSupported = $0.presence { false } else { true } }
        return supporting.count > 1 && supporting.filter(\.isOn).count == 1
    }
    /// Plugin and project rows are listed, read-only, never ticked (the "Inferred" Project items line, RD26).
    var isReadOnly: Bool { row.isPlugin || row.isProject }
    var isTickable: Bool { !isReadOnly && !isPending && !row.writableMembers.isEmpty }

    /// The count column (mock S19): the sessions, "0" for a Never ran row, "–" when it is not known.
    var usage: UsageShare {
        if isPending { return .unknown }
        if total > 0 { return .used(total) }
        return isNeverRan ? .idle : .unknown
    }
}

/// The hero row's figures (mock D2, D45, S11): nil while they are pending.
struct EquipFigures: Equatable, Sendable {
    var installed: Int?
    var inUse: Int?
    var neverUsed: Int?
    /// Never used rows open to a removal suggestion (not kept, not too new, not plugin or project): "2 ready to decide".
    var readyToDecide: Int?
    var worthAdding: Int?
    /// The rows in one agent only (Subagents' third tile) and the Never ran ones that are read-only (its second tile's sub).
    var oneAgentOnly: Int?
    /// Of those, the ones SpaceVibe can copy to another agent (a read-only row has no copy).
    var oneAgentCopyable: Int?
    var neverRanReadOnly: Int?
    /// The agents the world reports that have the kind, by name: "Across 2 agents", "Across Claude Code and Codex".
    var agentNames: [String] = []
    var agents: Int { agentNames.count }
}

/// Everything the Skills or Subagents page shows, from the store and the page's view state. Pure, so the hero, the pills, the
/// rows, the header button and the panel read one value and cannot disagree (AR3).
struct EquipListModel: Sendable {
    enum Phase: Equatable, Sendable {
        /// `loadout.rows` has not answered yet.
        case loading
        /// It could not be read and nothing was read before.
        case failed(String)
        /// No CLI has one.
        case empty
        case normal
    }

    let kind: EquipKind
    let phase: Phase
    /// The first usage scan is running: rows are drawn as skeletons (mock S73).
    let isScanning: Bool
    let figure: PageFigure
    let view: EquipViewState
    /// The shown CLIs, in the fixed order (the strip's slots).
    let clis: [CoreRegistryCLI]
    /// Every row of the kind, most sessions first (RD22, D33).
    let all: [EquipListRow]
    /// The rows the filters show, in the same order.
    let visible: [EquipListRow]
    /// The suggested Never ran rows shown (current pill, agent pick and search) that can be ticked: what `selectSuggested`
    /// ticks.
    let suggested: [String]
    /// Shown CLIs whose folder could not be read.
    let unreadable: [CoreRegistryCLI]
    let roots: [String: String]
    /// The toolbar's search (⌘F): `visible` and `suggested` keep only the rows it matches; the figures count every row.
    var query = FrameSearchQuery("")
    /// The rows the CLI pick leaves, before the pill and the search: what the pill counts count.
    var inScope: [EquipListRow] = []
    /// Every suggested row id of the kind, before any filter (`FrameWorld.suggested`).
    var suggestedAll: Set<String> = []
    /// The Keep list.
    var kept: Set<String> = []
    /// The rows that are a Balance gap, most sessions first (`FrameWorld.balanceGaps`).
    var worthOrder: [String] = []
    /// `loadout.rows` failed again after an earlier read: the rows shown are the last ones read (mock S75).
    var isStale = false

    static let loadingTitle = "Reading your CLI folders…"

    // MARK: Derived

    /// A filter pill's count: the rows the agent pick leaves that the pill keeps, before the search (the search filters the
    /// list, never the figures, AR3); nil while the first scan counts.
    func filterCount(_ filter: EquipFilter) -> Int? {
        guard !isScanning, phase == .normal else { return nil }
        return inScope.filter(filter.keeps).count
    }

    /// Never ran rows of the kind, plugin and project ones included (a fact, RD-R2).
    var neverRan: [EquipListRow] { all.filter(\.isNeverRan) }
    /// The Worth adding rows, most sessions first.
    var worth: [EquipListRow] { worthOrder.compactMap { id in all.first { $0.id == id } } }
    /// The top total of the kind: the meters are drawn against it.
    var maxTotal: Int { max(1, all.map(\.total).max() ?? 0) }

    var figures: EquipFigures {
        let agents = supporting.map(\.name)
        var installed: Int?
        if case .count(let n, _) = figure { installed = n }
        guard installed != nil, !isScanning, phase == .normal else { return EquipFigures(installed: installed, agentNames: agents) }
        return EquipFigures(installed: installed, inUse: all.filter(\.isInUse).count, neverUsed: neverRan.count,
                            readyToDecide: neverRan.filter { suggestedAll.contains($0.id) }.count, worthAdding: worthOrder.count,
                            oneAgentOnly: oneAgentOnly.count,
                            oneAgentCopyable: oneAgentOnly.filter { !EquipPanelFacts.copyTargets($0, kind: kind).isEmpty }.count,
                            neverRanReadOnly: neverRan.filter(\.isReadOnly).count,
                            agentNames: agents)
    }

    /// The shown agents that have the kind, and those the registry reports without it (the list foot of mock S41).
    var supporting: [CoreRegistryCLI] { clis.filter { $0.supports.supports(kind.kind) } }
    var unsupported: [CoreRegistryCLI] { clis.filter { !$0.supports.supports(kind.kind) } }

    /// The rows in one agent only, most sessions first (Subagents' idle list, `railIdle`, lists the used ones).
    var oneAgentOnly: [EquipListRow] { all.filter(\.isOneAgentOnly) }

    /// The ticked rows shown that SpaceVibe may write: what the removal review lists and `Remove N Folders` takes.
    var picked: [EquipListRow] { visible.filter { view.ticked.contains($0.id) && $0.isTickable } }
    var tickable: [String] { visible.filter(\.isTickable).map(\.id) }

    func row(_ id: String?) -> EquipListRow? { id.flatMap { id in all.first { $0.id == id } } }

    /// The row Space ticks in select mode: the selected one while it is shown and can be ticked, as its checkbox would.
    func spaceTicks(_ selection: String?) -> String? {
        visible.first { $0.id == selection && $0.isTickable }?.id
    }

    /// The header button (mock S32, S47): `Select`, `Done` in select mode.
    var selectTitle: String { view.isSelecting ? "Done" : FrameHeaderButton.selectTitle }
    /// Select works once the rows are read and counted (mock S73: disabled while scanning or failed).
    var canSelect: Bool { phase == .normal && !isScanning }

    /// The search hides every row the filters would show: the page says "No skills match" with Clear Search.
    var isSearchMiss: Bool { phase == .normal && !query.isEmpty && visible.isEmpty }

    /// The list's line when the pill or the agent pick leaves nothing.
    var noMatch: String {
        let who = view.cli.flatMap { id in clis.first { $0.id == id }?.name } ?? "these agents"
        guard !inScope.isEmpty else { return "No \(kind.noun) is loaded by \(who)." }
        switch view.filter {
        case .all: return "No \(kind.noun) is loaded by \(who)."
        case .inUse: return "No \(kind.noun) loaded by \(who) ran in the logs read."
        case .neverRan:
            let allRan = inScope.allSatisfy { $0.row.status == .ran }
            return "Every \(kind.noun) loaded by \(who) ran\(allRan ? "" : " or is Unmeasurable")."
        case .worthAdding: return "No \(kind.noun) used in one pinned agent is missing in another."
        case .oneAgentOnly: return "No \(kind.noun) loaded by \(who) is in one agent only."
        }
    }

    var emptyTitle: String { "No \(kind.plural) installed" }
    var emptyText: String {
        "No agent has a \(kind.noun) yet. Drop a folder into an agent’s \(kind.folderWord) folder and it shows here."
    }

    /// `Remove…` (panel, row menu): the explicit removal, for a row SpaceVibe may write.
    func canRemove(_ row: EquipListRow) -> Bool { row.isTickable }

    // MARK: Building

    @MainActor
    static func from(_ store: FrameStore, kind: EquipKind, view: EquipViewState, query: FrameSearchQuery = FrameSearchQuery(""),
                     now: Date = Date()) -> EquipListModel {
        var failure: String?
        var stale = false
        if case .failed(let message) = store.states[.loadout] {
            failure = message
            stale = store.snapshot.loadout != nil
        }
        var list = make(kind: kind, world: store.world(now: now), loading: store.loading, failed: store.failedEmpty, failure: failure,
                        view: view, query: query, now: now)
        list.isStale = stale
        return list
    }

    static func make(kind: EquipKind, world: FrameWorld, loading: Set<FrameSource>, failed: Set<FrameSource>, failure: String?,
                     view: EquipViewState, query: FrameSearchQuery = FrameSearchQuery(""), now: Date) -> EquipListModel {
        let snapshot = world.snapshot
        let scanning = snapshot.loadout?.usage == .scanning
        let figure = world.figure(for: kind.page, loading: loading, failed: failed)
        let clis = world.clis
        let supporting = clis.filter { $0.supports.supports(kind.kind) }.map(\.id)
        let folders = snapshot.loadout?.folders ?? []
        // Subagents marks no Balance gap (its mock has no "Worth adding"): no violet ring, pill or tile.
        let gaps = kind.marksGaps ? world.balanceGaps.filter { $0.row.kind == kind.kind } : []
        let gapCLIs = Dictionary(gaps.map { ($0.row.id, $0.missingIn) }, uniquingKeysWith: { first, _ in first })
        let built = world.rows(kind.kind).map { row -> EquipListRow in
            let readers = RowReaders(readers: world.readers(of: row), registry: snapshot.registry, kind: kind.kind, folders: folders)
            let counted = supporting.compactMap { row.cell($0).count }
            return EquipListRow(
                row: row, readers: readers, toggles: CLIToggleStates.states(row, clis: clis, readers: readers, noun: kind.noun),
                total: counted.reduce(0, +), hasUnknown: supporting.contains { row.cell($0) == .unknown }, isPending: scanning,
                gapCLIs: scanning ? [] : gapCLIs[row.id] ?? [])
        }
        // Most sessions first; equal totals keep the core's order (RD22). Only used rows are ranked (mock S23).
        var all = built.enumerated().sorted { a, b in a.element.total != b.element.total ? a.element.total > b.element.total : a.offset < b.offset }
            .map(\.element)
        var place = 0
        for index in all.indices where all[index].isInUse {
            place += 1
            all[index].rank = place
        }
        // A CLI hidden in Settings › CLIs since it was picked reads as All agents, as the menu shows it.
        let inScope = all.filter { row in world.shownScope(view.cli).map { row.row.presence($0) == .on } ?? true }
        let visible = inScope.filter { (scanning || view.filter.keeps($0)) && query.matches($0.row.searchFields) }
        let suggestedIDs = world.suggested
        let suggested = visible.filter { $0.isNeverRan && suggestedIDs.contains($0.id) && $0.isTickable }.map(\.id)
        let unreadable = clis.filter { cli in all.contains { $0.row.cell(cli.id) == .unknown } }
        let phase: Phase
        if snapshot.loadout == nil {
            phase = failure.map(Phase.failed) ?? .loading
        } else {
            phase = all.isEmpty ? .empty : .normal
        }
        return EquipListModel(kind: kind, phase: phase, isScanning: scanning, figure: figure, view: view, clis: clis, all: all,
                              visible: visible, suggested: suggested, unreadable: unreadable, roots: snapshot.loadout?.roots ?? [:],
                              query: query, inScope: inScope, suggestedAll: suggestedIDs, kept: world.facts.findings.kept,
                              worthOrder: scanning ? [] : gaps.map(\.row.id))
    }
}
