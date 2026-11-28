import Foundation

/// What the Skills panel says and offers for the selected skill (RS-T6; SP-R10 to SP-R14, the mock's `skills-c` right half).
/// Pure: built from the ranked row (`SkillsRankedRow`: the Equip row with its readers map, toggles and cells) and the Keep
/// list, so the panel, its buttons and the tests read one value and cannot disagree.
///
/// Where an agent reads the skill from comes from the row's readers map (`ItemReaders`: each member's `folder`, the folder's
/// `readBy` and `ownedBy`, inventory.md "Readers map"); a row with no map says only whether the agent has it. Which action an
/// agent's row offers is the tile grid's own rule (`EquipToggles.intent`), so a button here and a tile there never disagree.
struct SkillPanelModel: Equatable, Sendable {
    /// Where one agent reads the skill from.
    enum Source: Hashable, Sendable {
        /// A copy in a folder that agent owns, and no other copy.
        case ownFolder
        /// Only a folder another agent owns, or the shared one (`~/.agents/skills`): that folder, with `~`.
        case readsFolder(String)
        /// The same skill in more than one folder the agent reads (the copies are not kept in sync).
        case copies(Int)
        /// The row has no readers map and the agent's cell says it has the skill.
        case installed
        case notInstalled
        /// The agent has no skills at all.
        case notSupported
        /// The agent's folder could not be read: whether it has the skill is not known.
        case unreadable

        var text: String {
            switch self {
            case .ownFolder: "own folder"
            case .readsFolder(let folder): "reads \(folder)"
            case .copies(let n): "reads \(n) copies"
            case .installed: "installed"
            case .notInstalled: "not installed"
            case .notSupported: "not supported"
            case .unreadable: "folder could not be read"
            }
        }

        var tone: PanelSourceTone {
            switch self {
            case .copies: .attention
            case .notInstalled, .notSupported, .unreadable: .quiet
            case .ownFolder, .readsFolder, .installed: .normal
            }
        }

        var isPath: Bool { if case .readsFolder = self { true } else { false } }
        /// The agent can read the skill.
        var isReading: Bool {
            switch self {
            case .ownFolder, .readsFolder, .copies, .installed: true
            case .notInstalled, .notSupported, .unreadable: false
            }
        }
    }

    struct Agent: Identifiable, Hashable, Sendable {
        let cli: CLIIdentity
        let source: Source
        let measure: PanelMeasure
        let action: PanelAgentAction

        var id: String { cli.id }
    }

    /// The buttons on the left of the bottom group.
    enum Leading: Hashable, Sendable {
        /// Opens the per-agent sheet (the app's `Remove…`); filled only when the page recommends it.
        case remove(isFilled: Bool)
        case keep
    }

    /// The icon buttons on the right of the bottom group.
    enum Trailing: Hashable, Sendable {
        case openFile, showInFinder
        /// The sheet's removal, where "Remove" is not already the left button.
        case remove
    }

    struct Figure: Hashable, Sendable {
        let label: String
        let value: String
        var unit: String?
    }

    let rowID: String
    let name: String
    let rank: Int?
    let subline: String
    let description: String?
    let figures: [Figure]
    let agents: [Agent]
    let leading: [Leading]
    let trailing: [Trailing]
    /// The `SKILL.md` to open, and the folder to show in Finder; nil when the core names none.
    let file: String?
    let folder: String?
    /// How many agents can read it of how many the page shows ("Available in N of M agents").
    let readableBy: Int
    let shown: Int
    /// Why the panel's Remove is disabled: removing the skill would also take a member the core refuses to remove (a link in a
    /// project, a plugin's). Nil when Remove works. The disabled button's tooltip.
    let removeBlock: String?

    // MARK: Building

    static func make(_ row: SkillsRankedRow, kept: Set<String>, now: Date, windowDays: Int? = nil) -> SkillPanelModel {
        let item = row.item
        let isKept = kept.contains(row.id)
        let top = max(1, item.row.cells.values.compactMap(\.count).max() ?? 0)
        let agents = row.reach.map { reach -> Agent in
            Agent(cli: reach.cli, source: source(item, reach: reach), measure: measure(item, cli: reach.cli.id, top: top),
                  action: action(item, cli: reach.cli.id))
        }
        let readable = row.reach.filter(\.reach.isLit).count
        let removable = !item.isReadOnly && !item.row.writableMembers.isEmpty
        let block = SkillsSelectModel.reachBlock(row)?.help
        var leading: [Leading] = []
        var trailing: [Trailing] = []
        let file = item.row.items.first { !$0.file.isEmpty }?.file
        let folder = item.row.items.first { !$0.path.isEmpty }?.path
        if file != nil { trailing.append(.openFile) }
        if folder != nil { trailing.append(.showInFinder) }
        if removable {
            if row.sessions == .zero && !isKept {
                // The page recommends the removal only for a skill it counts as ready to decide: a new one is not.
                leading = [.remove(isFilled: row.isReadyToDecide && block == nil), .keep]
            } else {
                trailing.append(.remove)
            }
        }
        let description = item.row.items.first?.description
        return SkillPanelModel(
            rowID: row.id, name: row.name, rank: row.rank, subline: subline(row, isKept: isKept),
            description: description.flatMap { $0.isEmpty ? nil : $0 }, figures: figures(row, readable: readable, now: now, windowDays: windowDays),
            agents: agents, leading: leading, trailing: trailing, file: file, folder: folder, readableBy: readable, shown: row.reach.count,
            removeBlock: block)
    }

    /// "Skill · in use", "Skill · never ran", then " · from a plugin" or " · project payments-web", " · added recently" and, for a skill that
    /// never ran and was kept, " · kept". A skill whose usage is not known says so, and one still being counted says that.
    static func subline(_ row: SkillsRankedRow, isKept: Bool = false) -> String {
        var parts = ["Skill"]
        switch row.sessions {
        case .count: parts.append("in use")
        case .zero: parts.append("never used")
        case .unknown: parts.append("usage unknown")
        case .pending: parts.append("counting sessions")
        }
        if row.isLocked {
            parts.append("from a plugin")
        } else if row.item.row.isProject {
            parts.append(row.projectName.map { "project \($0)" } ?? "project")
        }
        if row.isRecentlyAdded { parts.append("added recently") }
        if isKept && row.sessions == .zero { parts.append("kept") }
        return parts.joined(separator: " \u{00B7} ")
    }

    /// Sessions over the shown agents (labelled "Sessions · last N days" when the scan reported its log window, RS-T10),
    /// "Available in N of M agents" and, when the core gives a first-seen time, "Added".
    static func figures(_ row: SkillsRankedRow, readable: Int, now: Date, windowDays: Int? = nil) -> [Figure] {
        var figures: [Figure] = []
        let sessions: String
        switch row.sessions {
        case .count(let n): sessions = NumberWording.count(n)
        case .zero: sessions = NumberWording.count(0)
        case .unknown: sessions = RankedSessionsCell.unknownText
        case .pending: sessions = FrameStatTile.pending
        }
        figures.append(Figure(label: SkillsRankedWording.column(windowDays: windowDays), value: sessions, unit: row.sessions == .count(1) ? "session" : "sessions"))
        figures.append(Figure(label: "Available in", value: NumberWording.count(readable),
                              unit: "of \(NumberWording.plural(row.reach.count, "agent"))"))
        if let seen = row.item.row.firstSeen {
            // "added 41 days ago" -> "41 days" and "ago"; "added just now" stays whole.
            let said = DayWording.added(secondsAgo: now.timeIntervalSince(seen))
            let text = said.hasPrefix("added ") ? String(said.dropFirst("added ".count)) : said
            if text.hasSuffix(" ago") {
                figures.append(Figure(label: "Added", value: String(text.dropLast(" ago".count)), unit: "ago"))
            } else {
                figures.append(Figure(label: "Added", value: text))
            }
        }
        return figures
    }

    /// Where `reach.cli` reads the skill from: the readers map when the row has one, else the agent's cell.
    static func source(_ item: EquipListRow, reach: SkillsAgentReach) -> Source {
        switch reach.reach {
        case .notSupported: return .notSupported
        case .unreadable: return .unreadable
        case .missing: return .notInstalled
        case .has: break
        }
        guard let readers = item.readers.readers else { return .installed }
        let id = reach.cli.id
        let read = readers.members.filter { $0.readBy.contains(id) }
        guard !read.isEmpty else { return .installed }
        // Links to one file are one copy: copies are files.
        let files = Set(read.map(\.realPath)).count
        if files > 1 { return .copies(files) }
        if read.contains(where: { $0.folderOwner == id && $0.folderReadBy.contains(id) }) { return .ownFolder }
        let folder = (read[0].folder as NSString).abbreviatingWithTildeInPath
        return .readsFolder(folder)
    }

    /// The agent's own sessions: a count, an en dash where nothing is measured, nothing where it lacks the skill.
    static func measure(_ item: EquipListRow, cli: String, top: Int) -> PanelMeasure {
        switch item.row.cell(cli) {
        case .sessions(let n, _, _, _), .runs(let n, _, _, _, _): .count(n, share: RankedSessionsCell.share(total: n, top: top))
        case .unmeasurable, .unknown: .unknown
        case .scanning: .pending
        case .missing, .notSupported: PanelMeasure.none
        }
    }

    /// Add where the agent cannot read the skill and it can be copied there; remove where pressing the tile would remove the
    /// agent's copy. Nothing for a plugin or project skill, for an agent that reads only another agent's folder (via), or for
    /// the last copy, which the bottom group's `Remove…` takes.
    static func action(_ item: EquipListRow, cli: String) -> PanelAgentAction {
        guard let toggle = item.toggles.first(where: { $0.cli.id == cli }) else { return .none }
        switch EquipToggles.intent(toggle, row: item.row, readers: item.readers) {
        case .none: return .none
        case .add: return .add
        case .removeFrom, .removeMembers, .confirm: return .remove
        }
    }
}

/// The panel's words that are not derived from a row.
enum SkillPanelWording {
    static let close = "Close"
    static let openFile = "Open SKILL.md"
    static let showInFinder = "Show in Finder"
    static let remove = "Remove"
    static let removeIcon = "Remove\u{2026}"
    static let keep = "Keep"
    static let agentColumn = "Agent"
    static let sessionsColumn = "Sessions"
    /// The toast of a Keep: the skill stays listed, and stops counting as ready to decide.
    static let kept = "Kept. It no longer counts as ready to decide."
    static let panel = "Skill details"
}
