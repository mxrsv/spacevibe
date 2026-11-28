import Foundation

/// The four filter pills of the Skills page (SP-R1): a single choice, each with its count.
enum SkillsPill: String, CaseIterable, Sendable {
    case all, inUse, neverRan, worthAdding

    var title: String {
        switch self {
        case .all: "All"
        case .inUse: "In use"
        case .neverRan: "Never used"
        case .worthAdding: "Worth adding"
        }
    }
}

/// Whether one agent can read one skill, as the page's logo strip shows it (SP-R6). "Reads" means the agent loads it from any
/// folder, its own or another agent's (`ItemReaders`: `loadout.rows`' `folders.readBy`); where a row carries no readers map the
/// agent's usage cell decides, and `missing` there means it cannot.
enum SkillsReach: Hashable, Sendable {
    case has, missing
    /// The agent's folder could not be read: whether it has the skill is not known, so it is never counted as missing.
    case unreadable
    case notSupported

    var isLit: Bool { self == .has }
}

/// One shown agent's reach for a skill, with the sentence its logo says (hover and VoiceOver).
struct SkillsAgentReach: Hashable, Sendable {
    let cli: CLIIdentity
    let reach: SkillsReach

    /// "Claude Code: has it", "Codex: missing"; the two cases the spec does not name read "could not be read" and "not supported".
    var help: String {
        switch reach {
        case .has: "\(cli.name): has it"
        case .missing: "\(cli.name): missing"
        case .unreadable: "\(cli.name): folder could not be read"
        case .notSupported: "\(cli.name): not supported"
        }
    }
}

/// What a ranked row says about use. A count that is not known is never 0 (RD-R10).
enum SkillsSessions: Hashable, Sendable {
    /// At least one counted session: ranked.
    case count(Int)
    /// Counted, and zero (never ran).
    case zero
    /// Unknown or unmeasurable: an en dash.
    case unknown
    /// The first usage scan is still running.
    case pending
}

/// One row of the ranked list: the Equip row it reads from, its place and what the page draws for it.
struct SkillsRankedRow: Identifiable, Sendable {
    let item: EquipListRow
    /// 1, 2, 3… for a skill with at least one session, nil for every other.
    let rank: Int?
    /// One per shown agent, in the page's order.
    let reach: [SkillsAgentReach]
    let sessions: SkillsSessions
    /// 20 or more sessions and some agent that could read it cannot (`SkillsRankedModel.worthAddingSessions`), not a plugin's.
    let isWorthAdding: Bool
    /// Never ran, can be removed and is not kept: the tile's "ready to decide".
    let isReadyToDecide: Bool

    var id: String { item.id }
    /// Some shown agent cannot read it, whatever its sessions: what the "missing somewhere" filter and its link count. An agent
    /// whose folder could not be read is not counted as missing (`SkillsReach.unreadable`).
    var isMissingSomewhere: Bool { reach.contains { $0.reach == .missing } }
    var name: String { item.name }
    var isInUse: Bool { if case .count = sessions { true } else { false } }
    var isNeverRan: Bool { sessions == .zero && item.isNeverRan }
    /// A plugin owns it: read-only, a lock after the name.
    var isLocked: Bool { item.row.isPlugin }
    /// It belongs to a project (read-only, listed beside a user skill of the same name): the project folder's own name, which
    /// the row's glyph and the panel's sub-line say. Nil for a skill that is not a project's; empty when the core names no project.
    var isProject: Bool { item.row.isProject }
    var projectName: String? { item.row.isProject ? CLIToggleStates.projectName(item.row) : nil }
    /// Its usage cell carries the "added recently" note (D63; `FrameRow.isRecentlyAdded`): a clock after the name.
    var isRecentlyAdded: Bool { item.row.isRecentlyAdded }
    var total: Int { if case .count(let n) = sessions { n } else { 0 } }

    /// "Belongs to project payments-web"; "Belongs to a project" when the core names none.
    static func projectHelp(_ name: String?) -> String {
        guard let name, !name.isEmpty else { return "Belongs to a project" }
        return "Belongs to project \(name)"
    }

    func matches(_ pill: SkillsPill) -> Bool {
        switch pill {
        case .all: true
        case .inUse: isInUse
        case .neverRan: isNeverRan
        case .worthAdding: isWorthAdding
        }
    }

    /// What VoiceOver reads: "lint-fixer, rank 1, 67 sessions, Claude Code: has it, Codex: missing, read-only plugin skill".
    var spoken: String {
        var parts = [name]
        if let rank { parts.append("rank \(NumberWording.count(rank))") }
        switch sessions {
        case .count(let n): parts.append(NumberWording.plural(n, "session"))
        case .zero: parts.append("never used")
        case .unknown: parts.append("usage unknown")
        case .pending: parts.append("counting sessions")
        }
        parts += reach.map(\.help)
        if isLocked { parts.append("read-only plugin skill") }
        if isProject { parts.append(Self.projectHelp(projectName)) }
        if isRecentlyAdded { parts.append("added recently") }
        return parts.joined(separator: ", ")
    }
}

/// What the four stat tiles and the four pills count (SP-R2), over every skill the page lists whatever the search, the agent
/// menu or the pill says.
struct SkillsCounts: Equatable, Sendable {
    /// Every skill.
    var installed = 0
    /// At least one counted session.
    var inUse = 0
    /// Counted sessions are zero.
    var neverRan = 0
    /// A skill whose usage is unknown, unmeasurable or still counting: in neither of the two above.
    var notKnown = 0
    /// Never ran, can be removed and is not kept.
    var readyToDecide = 0
    var worthAdding = 0
    /// Some shown agent cannot read it, any session count (the hidden fifth filter and the panel's "see all" link).
    var missingSomewhere = 0
    /// The agents the core reports as shown.
    var agents = 0

    func count(_ pill: SkillsPill) -> Int {
        switch pill {
        case .all: installed
        case .inUse: inUse
        case .neverRan: neverRan
        case .worthAdding: worthAdding
        }
    }
}

/// The Skills page's own derivation (RS-T4, RS-T5): the ranked rows, the counts of the tiles and pills, and which rows a pill
/// shows. Pure: built from the Equip rows (`EquipListModel.all`: the world's skill rows with their sessions, readers and
/// toggles) and the Keep list, so the page, the tiles and the tests read one value.
///
/// Order: skills with a session first, most sessions first, then skills that never ran, then skills whose usage is unknown or
/// still counting. Within each group, and between equal counts, the order is the core's (the index in `EquipListModel.all`,
/// which the core's own row order sets), so the same data always ranks the same way. A rank is the place in that order
/// (1, 2, 3…), so two skills with the same count take consecutive ranks.
struct SkillsRankedModel: Sendable {
    /// Sessions a skill needs, in total over the shown agents, to be worth adding where an agent lacks it (NDS2, a threshold the
    /// agent picked: the spec lists it as inferred).
    static let worthAddingSessions = 20

    /// Every skill, ranked order.
    let rows: [SkillsRankedRow]
    let counts: SkillsCounts
    /// The usage scan is running: the in-use, never-ran and worth-adding figures are not known yet.
    let isCounting: Bool
    /// The busiest skill's count: the meters are drawn against it.
    let top: Int
    /// How many days the logs behind the counts reach back (`SkillsLogWindow`); nil when the scan has not reported a window and
    /// while it runs, so the list header and the panel say plain "Sessions" and never a number the core did not give.
    var windowDays: Int?

    func rows(_ pill: SkillsPill) -> [SkillsRankedRow] { rows.filter { $0.matches(pill) } }

    /// The hidden fifth filter: the skills some shown agent cannot read, in rank order.
    var rowsMissingSomewhere: [SkillsRankedRow] { rows.filter(\.isMissingSomewhere) }

    /// The pill's count, nil while it is being counted (only the three that need usage).
    func figure(_ pill: SkillsPill) -> Int? { pill == .all || !isCounting ? counts.count(pill) : nil }

    static func make(rows source: [EquipListRow], clis: [CoreRegistryCLI], kept: Set<String>, isCounting: Bool,
                     windows: CoreUsageWindows? = nil, now: Date = Date()) -> SkillsRankedModel {
        struct Built {
            let item: EquipListRow
            let group: Int
            let order: Int
            let sessions: SkillsSessions
        }
        let built = source.enumerated().map { order, item -> Built in
            let sessions: SkillsSessions
            if item.isPending {
                sessions = .pending
            } else if item.total > 0 {
                sessions = .count(item.total)
            } else {
                sessions = item.isNeverRan ? .zero : .unknown
            }
            let group: Int
            switch sessions {
            case .count: group = 0
            case .zero: group = 1
            case .unknown, .pending: group = 2
            }
            return Built(item: item, group: group, order: order, sessions: sessions)
        }
        let ordered = built.sorted { a, b in
            if a.group != b.group { return a.group < b.group }
            if a.group == 0, a.item.total != b.item.total { return a.item.total > b.item.total }
            return a.order < b.order
        }
        var place = 0
        let rows = ordered.map { entry -> SkillsRankedRow in
            var rank: Int?
            if case .count = entry.sessions {
                place += 1
                rank = place
            }
            let agents = clis.map { SkillsAgentReach(cli: CLIIdentity(id: $0.id, name: $0.name), reach: Self.reach(entry.item, cli: $0)) }
            let worth = rank != nil && entry.item.total >= worthAddingSessions && !entry.item.row.isPlugin
                && agents.contains { $0.reach == .missing }
            let ready = entry.sessions == .zero && entry.item.isNeverRan && entry.item.row.isSuggested(kept: kept)
                && !entry.item.row.writableMembers.isEmpty
            return SkillsRankedRow(item: entry.item, rank: rank, reach: agents, sessions: entry.sessions, isWorthAdding: worth,
                                   isReadyToDecide: ready)
        }
        var counts = SkillsCounts(installed: rows.count, agents: clis.count)
        for row in rows {
            if row.isInUse { counts.inUse += 1 }
            if row.isNeverRan { counts.neverRan += 1 }
            if !row.isInUse && !row.isNeverRan { counts.notKnown += 1 }
            if row.isReadyToDecide { counts.readyToDecide += 1 }
            if row.isWorthAdding { counts.worthAdding += 1 }
            if row.isMissingSomewhere { counts.missingSomewhere += 1 }
        }
        return SkillsRankedModel(rows: rows, counts: counts, isCounting: isCounting, top: rows.map { $0.total }.max() ?? 0,
                                 windowDays: isCounting ? nil : SkillsLogWindow.days(windows, now: now))
    }

    /// From the Equip page model: its skill rows and shown agents, with the world's Keep list and the last scan's log window.
    static func make(from list: EquipListModel, kept: Set<String>, windows: CoreUsageWindows? = nil, now: Date = Date()) -> SkillsRankedModel {
        make(rows: list.all, clis: list.clis, kept: kept, isCounting: list.isScanning, windows: windows, now: now)
    }

    /// Whether `cli` can read the skill in `item`: the readers map first (the agent loads it from some folder, its own or
    /// another's), else the usage cell. A cell that says unknown stays unknown, and an agent without skills reads not supported.
    static func reach(_ item: EquipListRow, cli: CoreRegistryCLI) -> SkillsReach {
        let cell = item.row.cell(cli.id)
        if !cli.supports.supports(item.row.kind) || cell == .notSupported { return .notSupported }
        if let readers = item.readers.readers, !readers.members(readBy: cli.id).isEmpty { return .has }
        switch cell {
        case .unknown: return .unreadable
        case .missing: return .missing
        case .sessions, .runs, .unmeasurable, .scanning, .notSupported: return .has
        }
    }

    // MARK: Words

    /// The four tiles, left to right (SP-R2). The last one's line is the page's one coloured line.
    var tiles: [Tile] {
        let figure = { (n: Int) -> String? in self.isCounting ? nil : NumberWording.count(n) }
        let neverNote = isCounting ? "Counting sessions" : "\(NumberWording.count(counts.readyToDecide)) ready to decide"
        var useNote = isCounting ? "Counting sessions" : "\(NumberWording.count(counts.neverRan)) never used"
        if !isCounting, counts.notKnown > 0 { useNote += " \u{00B7} \(NumberWording.count(counts.notKnown)) not known" }
        return [
            Tile(icon: .skills, label: "Installed", figure: NumberWording.count(counts.installed), unit: "skills",
                 note: "Across \(NumberWording.plural(counts.agents, "agent"))"),
            Tile(icon: .activity, label: "In use", figure: figure(counts.inUse), unit: "of \(NumberWording.count(counts.installed))",
                 note: useNote),
            Tile(icon: .circleDashed, label: "Never used", figure: figure(counts.neverRan), unit: "skills", note: neverNote),
            Tile(icon: .copy, label: "Worth adding", figure: figure(counts.worthAdding), unit: "skills",
                 note: "\(Self.worthAddingSessions)+ sessions, missing somewhere", emphasis: true),
        ]
    }

    struct Tile: Equatable, Sendable {
        let icon: FrameIcon
        let label: String
        /// Nil while the scan counts.
        let figure: String?
        let unit: String
        let note: String
        var emphasis = false
    }
}

/// The span of logs the session counts cover (RS-T10): `usage.scan` returns one window per agent, and the store keeps it.
enum SkillsLogWindow {
    /// Whole UTC days from the oldest day any agent's logs reach back to today (usage days are UTC dates). Agents have their own
    /// windows; the longest is used, because a skill's count is the sum over agents and the oldest log is where counting began.
    /// Nil when no window is known or no agent has a dated log: the caller says plain "Sessions". A day in the future (a clock
    /// that moved back) reads 0, never negative.
    static func days(_ windows: CoreUsageWindows?, now: Date) -> Int? {
        guard let windows else { return nil }
        let days = [windows.claude.oldest, windows.codex.oldest].compactMap { $0 }
            .compactMap { EquipListModel.daysAgo(String($0.prefix(10)), now: now) }
        return days.max().map { max(0, $0) }
    }
}

/// The ranked list's header wording (SP-R4).
enum SkillsRankedWording {
    static let heading = "All skills \u{00B7} most used first"
    /// The list header, with no hidden filter and no known window.
    static let column = "Sessions"
    /// "Sessions", or "Sessions · last 24 days" once the scan has reported its window ("last day" for 1, "today" for 0).
    static func column(windowDays: Int?) -> String {
        guard let days = windowDays else { return column }
        switch days {
        case ..<1: return "\(column) \u{00B7} today"
        case 1: return "\(column) \u{00B7} last day"
        default: return "\(column) \u{00B7} last \(NumberWording.count(days)) days"
        }
    }
    /// The list's heading while the hidden filter shows the skills missing somewhere.
    static func missingHeading(count: Int) -> String { "Missing somewhere \u{00B7} \(NumberWording.count(count))" }
    /// What the list says when the hidden filter leaves nothing.
    static func noneMissing(agent: String?) -> String { "No skill is missing somewhere\(agent.map { " for \($0)" } ?? "")." }
    /// What the list says when a pill, the agent menu or the search leaves nothing.
    static func noMatch(pill: SkillsPill, agent: String?) -> String {
        let who = agent.map { " for \($0)" } ?? ""
        switch pill {
        case .all: return "No skill\(who)."
        case .inUse: return "No skill in use\(who)."
        case .neverRan: return "No skill that was never used\(who)."
        case .worthAdding: return "No skill worth adding\(who)."
        }
    }
}
