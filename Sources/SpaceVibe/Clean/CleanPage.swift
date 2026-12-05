import Foundation

/// What Clean reads: the store's world and the state of its on-demand `clean.scan`, or a fixed set for a shot.
struct CleanInputs {
    let world: FrameWorld
    let figure: PageFigure
    /// The sentence of a source the page needs that failed with nothing read before.
    var failure: String?
    /// `clean.scan` failed after an earlier one was read: the rows are that earlier one's.
    var rescanFailure: String?
    /// A `clean.scan` is in flight (the first one, or Scan Again).
    var isMeasuring = false
    let now: Date
    /// A shot's move in progress; nil reads the page state's own run.
    var move: CleanMoveRun.Snapshot?
    /// A shot's selection; nil reads the route.
    var selection: String?

    @MainActor
    static func live(_ store: FrameStore, now: Date = Date()) -> CleanInputs {
        let world = store.world(now: now)
        let failed = store.failedEmpty
        let failure = failed.compactMap { source -> String? in
            if case .failed(let sentence) = store.states[source] { return sentence }
            return nil
        }.first
        var rescan: String?
        if case .failed(let sentence) = store.states[.clean], store.snapshot.clean != nil { rescan = sentence }
        return CleanInputs(world: world, figure: world.figure(for: .clean, loading: store.loading, failed: failed), failure: failure,
                           rescanFailure: rescan, isMeasuring: store.reading.contains(.clean), now: now)
    }
}

/// The three groups of the list, in the order of CL4 (mock C1): equipment first, then logs, then caches.
enum CleanGroupKind: String, CaseIterable, Sendable {
    case equipment, logs, caches

    var title: String {
        switch self {
        case .equipment: "Equipment"
        case .logs: "Logs"
        case .caches: "Caches"
        }
    }

    /// Where the group's rows go (mock S101), the group total's tooltip.
    var destination: String {
        self == .equipment
            ? "Can be removed. SpaceVibe keeps it in its own trash for 30 days, so Undo brings it back"
            : "Can be moved to the macOS Trash"
    }
}

/// One row of Clean as the list draws it (mock C1 to C10). Pure: every word and figure is decided here.
struct CleanRowModel: Identifiable, Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case skill, subagent, hook, logs, cache

        var icon: FrameIcon {
            switch self {
            case .skill: .skills
            case .subagent: .subagents
            case .hook: .hooks
            case .logs: .scrollText
            case .cache: .database
            }
        }

        var word: String {
            switch self {
            case .skill: "Skill"
            case .subagent: "Subagent"
            case .hook: "Hook"
            case .logs: "Logs"
            case .cache: "Cache"
            }
        }
    }

    /// Why a row cannot move now, as its marker and its dimmed look say it.
    enum Hold: Equatable, Sendable {
        /// A plugin, project or Codex-only Hook row (CL-R1): listed, never moved.
        case readOnly
        /// Logs or caches held by a session or a process (CL-R5): the core's sentence.
        case locked(CleanLock)
        /// Its size cannot be measured (an unreadable logs folder, an item the scan has no size for): never offered.
        case unknown
    }

    struct Agent: Equatable, Sendable {
        let id: String
        let name: String
    }

    let id: String
    let group: CleanGroupKind
    let kind: Kind
    let title: String
    let isMono: Bool
    let agents: [Agent]
    /// What it frees: nil while measuring, for a Hook (it moves no files) and when not measured.
    let bytes: Int64?
    let hold: Hold?
    /// A row added in the last day (CL-R1): it carries the clock marker and never comes pre-ticked.
    let isFresh: Bool
    let size: SizedRowSize
    let middle: SizedRowMiddle
    let marker: FrameIcon?
    let markerHelp: String
    /// The row can hold a tick now (not held, measured, the page ready).
    let isOpen: Bool

    var isDimmed: Bool { hold != nil }
    var isLocked: Bool { if case .locked = hold { true } else { false } }

    /// What VoiceOver reads and the row's tooltip: "Cache · cache/ · in use".
    var spoken: String { "\(kind.word) · \(title)" + (isLocked ? " · in use" : "") }
}

/// One group of the list: its head (title, count, the total of what can go, in MB) and its rows. While the first scan runs
/// the total is a skeleton and a group the scan has not listed yet shows skeleton rows.
struct CleanGroup: Identifiable, Equatable, Sendable {
    let kind: CleanGroupKind
    let rows: [CleanRowModel]
    /// "2.0 MB"; nil while measuring.
    let total: String?
    let skeletons: Int

    var id: CleanGroupKind { kind }
    var count: Int { rows.count + skeletons }
}

/// One small tile of the hero row (mock `tileB`): the figure in MB and the sub-line; a nil figure is the pending block.
struct CleanTile: Equatable, Sendable {
    let kind: CleanGroupKind
    let value: String?
    let sub: String

    var icon: FrameIcon {
        switch kind {
        case .logs: .scrollText
        case .caches: .database
        case .equipment: .skills
        }
    }
}

/// Everything Clean shows for one world and one page state (PT-R4; the dark mock's `src/pages/clean.mjs`, mock C1 to C12,
/// S101, S102, D47). The hero is what can be cleaned, the same `FrameWorld.figure(for: .clean)` the sidebar shows, in MB
/// (AR3, D47). Pure: the views draw it, the tests read it.
struct CleanPage: Equatable, Sendable {
    enum Phase: Equatable, Sendable {
        /// The first `clean.scan` or the usage scan is running: no total yet.
        case measuring
        case failed
        case ready
        /// A move runs: nothing can be ticked, the review shows the progress and Cancel.
        case moving
    }

    /// The list foot for the shown CLIs `clean.scan` does not cover (mock C11, S38).
    static let notSupportedSuffix = ": not supported yet"
    static let emptyLine = "Nothing to clean right now."
    static let listTitle = "Equipment, logs and caches"

    let phase: Phase
    let isSelecting: Bool
    /// The hero figure ("780"), nil while measuring.
    let heroValue: String?
    let heroSub: String
    let tiles: [CleanTile]
    let groups: [CleanGroup]
    let banners: [CleanBanner]
    /// "Cursor CLI and OpenCode: not supported yet"; nil when the scan covers every shown CLI.
    let notSupportedLine: String?
    /// Nothing at all is listed and the scan answered (mock C12).
    let isEmpty: Bool
    /// The search hides every row.
    let isSearchMiss: Bool
    /// The log age the list card's dropdown shows (30, 90 or 180 days).
    let logAge: Int
    /// The ticked open rows the search shows, in list order: what the review lists, the counts and figures add up and the
    /// write takes.
    let ticked: [String]
    let selectedBytes: Int64
    let cleanableBytes: Int64
    /// Every row that may hold a tick now: a tick on any other row is dropped, never kept for when the lock ends.
    let tickable: Set<String>
    /// The progress of a running move, for the review.
    let moveBand: CleanMoveBand?

    var rows: [CleanRowModel] { groups.flatMap(\.rows) }
    /// The rows the arrow keys walk.
    var order: [String] { rows.map(\.id) }
    var hasRows: Bool { !rows.isEmpty }
    /// Select mode can start: the sizes are known and something is listed.
    var canSelect: Bool { phase == .ready && !isEmpty }

    func row(_ id: String?) -> CleanRowModel? { id.flatMap { id in rows.first { $0.id == id } } }

    /// `isWriting`: Clean's write is pending (`FrameWrite.cleanControl`), its move or the re-read after it: nothing can be
    /// ticked, so a press never meets a pending control.
    init(_ inputs: CleanInputs, ticked: Set<String> = [], isSelecting: Bool = false, move: CleanMoveRun.Snapshot = .idle,
         isWriting: Bool = false, query: FrameSearchQuery = FrameSearchQuery("")) {
        let world = inputs.world
        let plan = world.clean
        let wording = InboxWording(world: world, now: inputs.now)
        let phase: Phase
        switch inputs.figure {
        case _ where move.isRunning: phase = .moving
        case .pending: phase = .measuring
        case .notMeasured where world.snapshot.clean == nil: phase = .measuring
        case .failed: phase = .failed
        default: phase = .ready
        }
        self.phase = phase
        let measuring = phase == .measuring || world.snapshot.clean == nil
        isEmpty = !measuring && phase != .failed && plan.isEmpty
        self.isSelecting = isSelecting && phase != .failed && phase != .measuring && !isEmpty

        let openAll = plan.openIDs
        tickable = openAll
        let open = phase == .ready && !isWriting ? openAll : []
        let mb = { (bytes: Int64) in NumberWording.megabytes(bytes) }
        let openLogs = plan.logs.filter { openAll.contains($0.id) }.map(\.bytes).reduce(0, +)
        let openCaches = plan.caches.filter { openAll.contains($0.id) }.map(\.cache.bytes).reduce(0, +)
        let openEquipment = plan.agentRows.filter { openAll.contains($0.id) }.compactMap(\.bytes).reduce(0, +)

        let rowsOf = CleanRows(world: world, wording: wording, now: inputs.now, measuring: measuring, open: open)
        let built: [CleanGroupKind: [CleanRowModel]] = [
            .equipment: plan.agentRows.map(rowsOf.agent),
            .logs: measuring && plan.logs.isEmpty ? rowsOf.countingLogs() : plan.logs.map(rowsOf.logs),
            .caches: plan.caches.map(rowsOf.cache),
        ]
        let meters = CleanRows.meters(built.values.flatMap { $0 })
        let totals: [CleanGroupKind: Int64] = [.equipment: openEquipment, .logs: openLogs, .caches: openCaches]
        var groups: [CleanGroupKind: CleanGroup] = [:]
        for kind in CleanGroupKind.allCases {
            let rows = CleanRows.ordered((built[kind] ?? []).map { meters($0) })
            let shown = query.filter(rows) { [$0.title, $0.kind.word] }
            let skeletons = measuring && kind == .caches && rows.isEmpty ? 2 : 0
            groups[kind] = CleanGroup(kind: kind, rows: shown, total: measuring ? nil : mb(totals[kind] ?? 0), skeletons: skeletons)
        }
        let all = CleanGroupKind.allCases.compactMap { groups[$0] }

        // Only ticked rows the search shows count: a tick the search hides is kept for when it shows again, but no press,
        // count or figure takes it (as Inbox, Skills and Hooks do).
        let shownIDs = Set(all.flatMap(\.rows).map(\.id))
        let listOrder = plan.agentRows.map(\.id) + plan.logs.map(\.id) + plan.caches.map(\.id)
        self.ticked = listOrder.filter { openAll.contains($0) && shownIDs.contains($0) && ticked.contains($0) }
        selectedBytes = plan.selectedBytes(Set(self.ticked)) ?? 0
        cleanableBytes = plan.cleanableBytes ?? 0
        logAge = plan.logs.first(where: { !$0.isUnreadable })?.ageDays
            ?? world.facts.cleanLogAges.values.first ?? CleanPlan.defaultLogAge
        moveBand = phase == .moving
            ? CleanMoveBand(progress: move.progress, selectedBytes: selectedBytes, isCancelling: move.isCancelling, canCancel: move.movesFiles)
            : nil

        // Hero and tiles (mock `heroTile` and `tileB` x3; C4: in select mode the sub-line says what is selected).
        let lockedLogs = plan.logs.filter { $0.isLocked && !$0.isUnreadable }.map(\.bytes).reduce(0, +)
        let lockedCaches = plan.caches.filter(\.isLocked).map(\.cache.bytes).reduce(0, +)
        let readOnly = plan.agentRows.filter(\.isReadOnly).count
        if measuring {
            heroValue = nil
            heroSub = "Measuring sizes"
            tiles = CleanGroupKind.logsFirst.map { CleanTile(kind: $0, value: nil, sub: "Waiting") }
        } else {
            heroValue = NumberWording.megabyteParts(cleanableBytes).figure
            heroSub = isEmpty ? "Nothing left"
                : self.isSelecting ? "\(mb(selectedBytes)) selected"
                : plan.lockedBytes > 0 ? "Plus \(mb(plan.lockedBytes)) in use" : "Nothing in use"
            tiles = isEmpty ? [] : [
                CleanTile(kind: .logs, value: NumberWording.megabyteParts(openLogs).figure,
                          sub: lockedLogs > 0 ? "\(mb(lockedLogs)) in use" : "Older than \(logAge) days"),
                CleanTile(kind: .caches, value: NumberWording.megabyteParts(openCaches).figure,
                          sub: lockedCaches > 0 ? "\(mb(lockedCaches)) in use" : "Rebuilt when needed"),
                CleanTile(kind: .equipment, value: NumberWording.megabyteParts(openEquipment).figure,
                          sub: readOnly > 0 ? "\(NumberWording.count(readOnly)) read-only"
                              : NumberWording.plural(plan.agentRows.count, "item")),
            ]
        }

        var banners: [CleanBanner] = []
        if phase == .failed { banners.append(.failed(inputs.failure ?? "SpaceVibe could not measure your CLI folders.")) }
        if let rescan = inputs.rescanFailure, phase != .failed { banners.append(.rescanFailed(rescan)) }
        if case .unreadable(let names, let paths) = wording.unreadable { banners.append(.unreadable(names: names, paths: paths)) }
        if !world.snapshot.usageProblems.isEmpty { banners.append(.usage(world.snapshot.usageProblems)) }
        if let stranded = world.snapshot.clean?.problems, !stranded.isEmpty { banners.append(.stranded(stranded)) }
        self.banners = banners

        isSearchMiss = !query.isEmpty && !all.contains { !$0.rows.isEmpty } && built.values.contains { !$0.isEmpty }
        // A group with no row shown is left out; while measuring the caches show skeleton rows.
        self.groups = phase == .failed || isEmpty ? [] : all.filter { !$0.rows.isEmpty || $0.skeletons > 0 }

        let uncovered = plan.notOffered.map(wording.name)
        notSupportedLine = uncovered.isEmpty || phase == .failed ? nil : "\(CLINames.sentence(uncovered))\(Self.notSupportedSuffix)"
    }

    // MARK: The write

    /// What a press takes: the given open rows (the review's ticks, or the panel's one row), each group's in list order.
    func request(_ world: FrameWorld, ids: [String]? = nil) -> CleanRequest {
        let plan = world.clean
        let wanted = Set(ids ?? ticked).intersection(plan.openIDs)
        let rows = plan.agentRows.filter { wanted.contains($0.id) }.map(\.row)
        let members = RowRemoval.members(rows, in: world)
        let logs = plan.logs.filter { wanted.contains($0.id) }
        let caches = plan.caches.filter { wanted.contains($0.id) }
        var names: [String: String] = [:]
        for log in logs { names[log.id] = "\(world.cliName(log.cli)) session logs" }
        for cache in caches { names[cache.id] = CleanRows.path(cache.cache.path) }
        return CleanRequest(rows: rows, members: members, logs: logs.map { CoreCleanLogPick(cli: $0.cli, olderThanDays: $0.ageDays) },
                            caches: caches.map(\.id), groupNames: names)
    }

    /// The equipment rows of a press whose file another CLI reads (or whose readers are not known): removing them names every
    /// reader first (RD-R11). At 2 CLIs no file is shared, so Clean never asks there (the mock's `MOCK.na`).
    func sharedRows(_ world: FrameWorld, ids: [String]? = nil) -> [FrameRow] {
        let wording = InboxWording(world: world, now: Date())
        return request(world, ids: ids).rows.filter(wording.asksBeforeRemoving)
    }

    /// The confirmation's lines for one press: every equipment row with every CLI that loses it, and every log and cache the
    /// same press moves to the macOS Trash, so the dialog names each target and what happens to it (FE-I). The shared rows
    /// come first (they are why it asks), then the logs and caches, then the rest, so the five lines the dialog shows before
    /// "and N more" never hide a whole kind.
    func confirmationItems(_ world: FrameWorld, ids: [String]? = nil) -> [RemoveConfirmation.Item] {
        let plan = world.clean
        let request = request(world, ids: ids)
        let picked = Set(request.logs.map { CleanPlan.LogRow.id($0.cli) } + request.caches)
        let wording = InboxWording(world: world, now: Date())
        let item = { (row: FrameRow) in InboxActions.item(row, losers: wording.losers(row).map(wording.name)) }
        let shared = request.rows.filter(wording.asksBeforeRemoving).map(item)
        let rest = request.rows.filter { !wording.asksBeforeRemoving($0) }.map(item)
        let logs = plan.logs.filter { picked.contains($0.id) }.map { log in
            RemoveConfirmation.Item(id: log.id, name: "\(world.cliName(log.cli)) session logs", icon: .scrollText, losers: [log.cli],
                                    detail: "\(NumberWording.plural(log.files, "file")) older than \(log.ageDays) days, to the macOS Trash")
        }
        let caches = plan.caches.filter { picked.contains($0.id) }.map { cache in
            RemoveConfirmation.Item(id: cache.id, name: CleanRows.path(cache.cache.path), icon: .database, losers: [cache.cli],
                                    detail: "\(world.cliName(cache.cli)) cache, to the macOS Trash")
        }
        return shared + logs + caches + rest
    }
}

extension CleanGroupKind {
    /// The hero row's tile order (mock `smallTiles`): Logs, Caches, Equipment.
    static let logsFirst: [CleanGroupKind] = [.logs, .caches, .equipment]
}

/// The words and figures of each row (mock `R`, `row()`). Pure.
struct CleanRows {
    let world: FrameWorld
    let wording: InboxWording
    let now: Date
    let measuring: Bool
    let open: Set<String>

    func agent(_ agent: CleanPlan.AgentRow) -> CleanRowModel {
        let row = agent.row
        let kind: CleanRowModel.Kind = switch row.kind {
        case .skill: .skill
        case .agent: .subagent
        case .hook: .hook
        }
        let fresh = agent.readOnly == nil && row.isRecentlyAdded
        let hold: CleanRowModel.Hold? = agent.readOnly != nil ? .readOnly : (!measuring && row.kind != .hook && agent.bytes == nil) ? .unknown : nil
        let size: SizedRowSize = switch (measuring, row.kind, agent.readOnly, agent.bytes) {
        case (true, _, _, _): .pending
        case (_, _, .some, _): .quiet("–")
        case (_, .hook, _, _): .quiet("No files")
        case (_, _, _, let bytes?): .figure(NumberWording.megabytes(bytes))
        case (_, _, _, nil): .quiet("Unknown")
        }
        var marker: FrameIcon?
        var help = ""
        if let readOnly = agent.readOnly {
            marker = .lockSimple
            help = Self.readOnlyHelp(readOnly)
        } else if fresh {
            marker = .clock
            help = "\(Self.capitalized(wording.added(row) ?? "added in the last day")), too new to judge. It starts unselected"
        }
        let agents = wording.agents(row).map { CleanRowModel.Agent(id: $0.id, name: $0.name) }
        return CleanRowModel(id: agent.id, group: .equipment, kind: kind, title: row.name, isMono: row.kind == .hook, agents: agents,
                             bytes: row.kind == .hook || measuring ? nil : agent.bytes, hold: hold, isFresh: fresh, size: size,
                             middle: .none, marker: marker, markerHelp: help, isOpen: open.contains(agent.id))
    }

    func logs(_ log: CleanPlan.LogRow) -> CleanRowModel {
        let agents = [CleanRowModel.Agent(id: log.cli, name: world.cliName(log.cli))]
        let title = "\(world.cliName(log.cli)) session logs"
        if log.isUnreadable {
            return CleanRowModel(id: log.id, group: .logs, kind: .logs, title: title, isMono: false, agents: agents, bytes: nil, hold: .unknown,
                                 isFresh: false, size: .quiet("Unknown"), middle: .none, marker: nil,
                                 markerHelp: "", isOpen: false)
        }
        return CleanRowModel(id: log.id, group: .logs, kind: .logs, title: title, isMono: false, agents: agents, bytes: log.bytes,
                             hold: log.lock.map(CleanRowModel.Hold.locked), isFresh: false, size: .figure(NumberWording.megabytes(log.bytes)),
                             middle: log.lock == nil ? .none : .word("In use"), marker: log.lock == nil ? nil : .lockSimple,
                             markerHelp: log.lock?.message ?? "", isOpen: open.contains(log.id))
    }

    func cache(_ cache: CleanPlan.CacheRow) -> CleanRowModel {
        CleanRowModel(id: cache.id, group: .caches, kind: .cache, title: Self.folderName(cache.cache.path), isMono: true,
                      agents: [CleanRowModel.Agent(id: cache.cli, name: world.cliName(cache.cli))], bytes: cache.cache.bytes,
                      hold: cache.lock.map(CleanRowModel.Hold.locked), isFresh: false, size: .figure(NumberWording.megabytes(cache.cache.bytes)),
                      middle: cache.lock == nil ? .none : .word("In use"), marker: cache.lock == nil ? nil : .lockSimple,
                      markerHelp: cache.lock?.message ?? "", isOpen: open.contains(cache.id))
    }

    /// While the first `clean.scan` counts: one log row per shown CLI the scan covers (Claude Code and Codex, RD42), its size
    /// a skeleton, nothing to tick (mock `clean-measuring`).
    func countingLogs() -> [CleanRowModel] {
        world.clis.filter { CoreCLI(rawValue: $0.id) != nil && $0.supports.logs }.map { cli in
            CleanRowModel(id: CleanPlan.LogRow.id(cli.id), group: .logs, kind: .logs, title: "\(cli.name) session logs", isMono: false,
                          agents: [CleanRowModel.Agent(id: cli.id, name: cli.name)], bytes: nil, hold: nil, isFresh: false, size: .pending,
                          middle: .none, marker: nil, markerHelp: "", isOpen: false)
        }
    }

    /// The meter of every row of 1 MB or more that is not held (mock C2): its share of the largest such size, the three
    /// largest in the brighter grey.
    static func meters(_ rows: [CleanRowModel]) -> (CleanRowModel) -> CleanRowModel {
        let metered = rows.filter { $0.hold == nil && ($0.bytes ?? 0) >= 1_000_000 }
        let largest = metered.compactMap(\.bytes).max() ?? 0
        let top = Set(metered.sorted { ($0.bytes ?? 0) > ($1.bytes ?? 0) }.prefix(3).map(\.id))
        return { row in
            guard largest > 0, row.hold == nil, let bytes = row.bytes, bytes >= 1_000_000 else { return row }
            return CleanRowModel(id: row.id, group: row.group, kind: row.kind, title: row.title, isMono: row.isMono, agents: row.agents,
                                 bytes: row.bytes, hold: row.hold, isFresh: row.isFresh, size: row.size,
                                 middle: .meter(share: Double(bytes) / Double(largest), isHigh: top.contains(row.id)), marker: row.marker,
                                 markerHelp: row.markerHelp, isOpen: row.isOpen)
        }
    }

    /// Inside a group (mock C1): rows that can go, largest first; then rows that move no files and rows in use; then
    /// read-only and unknown rows. Equal rows keep their order.
    static func ordered(_ rows: [CleanRowModel]) -> [CleanRowModel] {
        func rank(_ row: CleanRowModel) -> Int {
            switch row.hold {
            case nil: row.bytes == nil ? 1 : 0
            case .locked: 1
            case .readOnly, .unknown: 2
            }
        }
        return rows.enumerated().sorted { lhs, rhs in
            let (a, b) = (rank(lhs.element), rank(rhs.element))
            if a != b { return a < b }
            let (x, y) = (lhs.element.bytes ?? -1, rhs.element.bytes ?? -1)
            if x != y { return x > y }
            return lhs.offset < rhs.offset
        }.map(\.element)
    }

    static func readOnlyHelp(_ readOnly: CleanPlan.ReadOnly) -> String {
        switch readOnly {
        case .plugin(let owner): owner.isEmpty ? "From a plugin: it can be opened, not moved" : "From the \(owner) plugin: it can be opened, not moved"
        case .project(let name): "A project item of \(name): it can be opened, not moved"
        case .hookNotWritten: "SpaceVibe edits only Claude Code hooks, so this one stays"
        }
    }

    static func capitalized(_ text: String) -> String { text.prefix(1).uppercased() + text.dropFirst() }

    /// `~/.codex/sessions`: the folder `logs.Walk` reads for that CLI (clean.md "What moves where").
    static func logsFolder(_ cli: String, world: FrameWorld) -> String {
        let root = world.snapshot.loadout?.roots[cli].map(path) ?? "~/.\(cli)"
        return "\(root)/\(cli == "claude" ? "projects" : "sessions")"
    }

    /// `cache/`, `shell-snapshots/`: a cache folder as the list names it.
    static func folderName(_ path: String) -> String { (path as NSString).lastPathComponent + "/" }

    /// A path as the page writes it: under the home folder with `~`.
    static func path(_ path: String) -> String { (path as NSString).abbreviatingWithTildeInPath }
}
