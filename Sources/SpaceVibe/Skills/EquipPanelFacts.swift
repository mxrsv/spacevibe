import Foundation

/// What the Skills or Subagents panel says about one row, its agents and a removal review, pure for the tests. Only what the
/// rows, the cells and the readers map carry (PT-R5): no per-day split, no span of the logs.
enum EquipPanelFacts {
    // MARK: One row selected (mock S24, S35)

    /// "Skill · most used · editable": the kind, what the logs say, and whether SpaceVibe may write it. Subagents says "in use"
    /// for every used row, "never ran", and a read-only row's owner then "read-only" (`subagents.mjs` `state`, S42).
    static func subLine(_ row: EquipListRow, kind: EquipKind) -> String {
        let usage: String
        let skills = kind.variant == .skills
        if row.isPending {
            usage = "counting sessions"
        } else if skills, row.rank == 1 {
            usage = "most used"
        } else if row.isWorthAdding {
            usage = "worth adding"
        } else if row.isInUse {
            usage = "in use"
        } else if row.isNeverRan {
            usage = row.row.isRecentlyAdded ? "too new to judge" : kind.neverTitle.lowercased()
        } else {
            usage = "sessions not known"
        }
        return [kind.noun, usage, skills ? editWord(row) : ownerWord(row)].joined(separator: " · ")
    }

    /// Subagents' owner words (`subagents.mjs`): "project ledger-api · read-only", "the design-kit plugin · read-only",
    /// "editable", or "open only" when nothing is writable.
    static func ownerWord(_ row: EquipListRow) -> String {
        if row.row.isPlugin { return "the \(pluginName(row.row)) plugin · read-only" }
        if row.row.isProject { return "project \(CLIToggleStates.projectName(row.row) ?? "") · read-only" }
        return row.row.writableMembers.isEmpty ? "open only" : "editable"
    }

    /// "editable", "from the design-kit plugin", "from project payments-web", or "open only" when nothing is writable.
    static func editWord(_ row: EquipListRow) -> String {
        if row.row.isPlugin { return "from the \(pluginName(row.row)) plugin" }
        if row.row.isProject { return "from project \(CLIToggleStates.projectName(row.row) ?? "")" }
        return row.row.writableMembers.isEmpty ? "open only" : "editable"
    }

    static func pluginName(_ row: FrameRow) -> String {
        row.items.first { FrameRow.isPluginOwner($0.owner) }?.owner ?? "a"
    }

    /// The marker after a list row's name (mock S20): a lock for a plugin or project item, a clock for one added in the last
    /// day; the wording goes in its help.
    static func marker(_ row: EquipListRow, now: Date) -> (icon: FrameIcon, help: String)? {
        if row.row.isPlugin { return (.lockSimple, "From the \(pluginName(row.row)) plugin, open only") }
        if row.row.isProject { return (.lockSimple, "From project \(CLIToggleStates.projectName(row.row) ?? ""), open only") }
        guard row.row.isRecentlyAdded else { return nil }
        let added = row.row.firstSeen.map { DayWording.added(secondsAgo: now.timeIntervalSince($0)) } ?? "added in the last day"
        return (.clock, "\(added.prefix(1).uppercased())\(added.dropFirst()), too new to judge")
    }

    /// The stats row (mock S3, S35, D42): Sessions; Available in N of M agents (Subagents: Installed in); Added, only when
    /// SpaceVibe saw it arrive.
    static func stats(_ row: EquipListRow, kind: EquipKind = .skills, clis: [CoreRegistryCLI], now: Date) -> [PanelStat] {
        let usage = row.usage
        let supporting = clis.filter { $0.supports.supports(row.row.kind) }
        let has = row.toggles.filter { toggle in toggle.isOn && supporting.contains { $0.id == toggle.cli.id } }.count
        var stats = [
            PanelStat(label: "Sessions", figure: usage.figure, unit: "sessions"),
            PanelStat(label: kind.variant == .skills ? "Available in" : "Installed in", figure: String(has), unit: "of \(NumberWording.plural(supporting.count, "agent"))"),
        ]
        if let added = addedFigure(row, now: now) { stats.append(PanelStat(label: "Added", figure: added, unit: "ago")) }
        return stats
    }

    /// "41 days", "2 hours": `DayWording.added` without its "added " and " ago".
    static func addedFigure(_ row: EquipListRow, now: Date) -> String? {
        guard let seen = row.row.firstSeen else { return nil }
        var text = DayWording.added(secondsAgo: now.timeIntervalSince(seen))
        if text.hasPrefix("added ") { text.removeFirst("added ".count) }
        guard text.hasSuffix(" ago") else { return nil }
        return String(text.dropLast(" ago".count))
    }

    /// One agent row of the panel (`agentBlock`).
    struct Agent: Equatable, Sendable {
        enum Action: Equatable, Sendable {
            /// Nothing to press: read through another agent's folder, a plugin's, or not addable.
            case none
            /// Trash: the agent's own copy goes (`removeFrom`, or the shared-file confirmation first).
            case remove
            /// Trash on the item's last file: `Remove…`, the explicit removal (D53).
            case removeLast
            /// Add: a copy into the agent's own folder; `worth` draws it violet (a Balance gap, mock S21, F2).
            case add(worth: Bool)
            /// A read-only item's agent (Subagents, mock S42): a lock in the action slot, nothing to press.
            case locked
        }

        let toggle: CLIToggleState
        let isInstalled: Bool
        let source: PanelAgentSource
        let usage: PanelAgentUsage
        let action: Action

        var id: String { toggle.cli.id }
        var name: String { toggle.cli.name }
    }

    /// Whether the panel shows a Sessions column: some agent counted a use (mock S2, S35).
    /// Subagents splits only when two or more agents counted one (`x.split` in `subagents.mjs`).
    static func hasSplit(_ row: EquipListRow, kind: EquipKind = .skills) -> Bool {
        let used = row.toggles.filter { (row.row.cell($0.cli.id).count ?? 0) > 0 }.count
        return !row.isPending && used >= (kind.variant == .skills ? 1 : 2)
    }

    /// One row per agent that has the kind, in the fixed order. Subagents (`agentBlock` of `subagents.mjs`) says no source and
    /// locks a read-only item's installed agents (S42).
    static func agents(_ row: EquipListRow, kind: EquipKind = .skills) -> [Agent] {
        let skills = kind.variant == .skills
        let split = hasSplit(row, kind: kind)
        let top = row.toggles.compactMap { row.row.cell($0.cli.id).count }.max() ?? 0
        return row.toggles.compactMap { toggle -> Agent? in
            if case .notSupported = toggle.presence { return nil }
            let cli = toggle.cli.id
            let usage: PanelAgentUsage = !split ? .hidden : (toggle.isOn ? row.row.cell(cli).count.map { .sessions($0, top: top) } ?? .unknown : .hidden)
            let locked = !skills && toggle.isOn && row.isReadOnly
            return Agent(toggle: toggle, isInstalled: toggle.isOn, source: skills ? source(row, cli: cli, isOn: toggle.isOn) : .none,
                         usage: usage, action: locked ? .locked : action(toggle, worth: row.gapCLIs.contains(cli)))
        }
    }

    /// Where the agent reads the item from (mock D25, D26): several files in amber, another agent's folder, a plugin's or a
    /// project's, or its own folder.
    static func source(_ row: EquipListRow, cli: String, isOn: Bool) -> PanelAgentSource {
        guard isOn else { return .none }
        if row.row.isPlugin { return .text("from a plugin") }
        if row.row.isProject { return .text("from the project") }
        guard let readers = row.readers.readers else { return .none }
        let read = readers.members.filter { $0.readBy.contains(cli) }
        let files = Set(read.map(\.realPath))
        if files.count > 1 { return .copies(files.count) }
        if readers.via(cli) != nil, let folder = readers.members.first(where: { $0.folderReadBy.contains(cli) })?.folder {
            return .path((folder as NSString).abbreviatingWithTildeInPath)
        }
        return .text("own folder")
    }

    static func action(_ toggle: CLIToggleState, worth: Bool) -> Agent.Action {
        if toggle.isOn {
            if toggle.isToggle { return .remove }
            return toggle.hold == .lastCopy ? .removeLast : .none
        }
        return toggle.isToggle ? .add(worth: worth) : .none
    }

    /// The file `Open` opens: the item's Markdown (`SKILL.md`, a Subagent's `.md`); nil when it has none.
    static func openFile(_ row: EquipListRow) -> String? {
        let file = row.row.items.first { !$0.file.isEmpty }?.file
        return file.flatMap { $0.lowercased().hasSuffix(".md") ? $0 : nil }
    }

    /// The agents a copy can go to (Subagents' `Copy to Codex`): the agent rows whose action is Add.
    static func copyTargets(_ row: EquipListRow, kind: EquipKind) -> [Agent] {
        agents(row, kind: kind).filter { if case .add = $0.action { true } else { false } }
    }

    /// The agents that read the row now and can lose it.
    static func installed(_ row: EquipListRow) -> [String] {
        row.toggles.filter { toggle in
            if case .notSupported = toggle.presence { return false }
            return toggle.isOn
        }.map(\.cli.name)
    }

    /// Subagents' trash help (`subagents.mjs` `actions`): "Remove from Claude Code", "Remove from both", "Remove from every agent".
    static func removeHelp(_ row: EquipListRow) -> String {
        let names = installed(row)
        switch names.count {
        case 1: return "Remove from \(names[0])"
        case 2: return "Remove from both"
        default: return "Remove from every agent"
        }
    }

    /// The help of a read-only lock (mock S42 `lockTitle`): "Project subagent (ledger-api): read-only. It can be copied, not
    /// removed".
    static func lockHelp(_ row: EquipListRow) -> String {
        let owner = row.row.isPlugin ? "the \(pluginName(row.row)) plugin" : "project \(CLIToggleStates.projectName(row.row) ?? "")"
        return "From \(owner): read-only. It can be copied, not removed"
    }

    /// The detail under a Never ran row of Subagents' idle list: its owner when read-only, else when SpaceVibe saw it arrive.
    static func neverRanLine(_ row: EquipListRow, now: Date) -> String? {
        if row.row.isPlugin { return "the \(pluginName(row.row)) plugin" }
        if row.row.isProject { return "project \(CLIToggleStates.projectName(row.row) ?? "")" }
        return addedLine(row, now: now)
    }

    // MARK: The idle task lists (mock S28)

    /// How many rows a task list shows before "See all".
    static let taskListCap = 4

    /// What a Never used row offers (mock S28): Keep and Remove when it is suggested, else the reason it is not.
    enum NeverUsedOffer: Equatable, Sendable {
        case keepOrRemove
        case tooNew
        case openOnly
        case kept
    }

    static func offer(_ row: EquipListRow, list: EquipListModel) -> NeverUsedOffer {
        if row.isReadOnly || !row.isTickable { return .openOnly }
        if row.row.isRecentlyAdded { return .tooNew }
        if list.kept.contains(row.id) { return .kept }
        return .keepOrRemove
    }

    /// "added 41 days ago" under a Never used row, when SpaceVibe saw it arrive.
    static func addedLine(_ row: EquipListRow, now: Date) -> String? {
        row.row.firstSeen.map { DayWording.added(secondsAgo: now.timeIntervalSince($0)) }
    }

    // MARK: The removal review (mock S32, S105)

    /// The files a whole-row removal takes (distinct real paths); the row's writable members without a readers map.
    static func folderCount(_ row: EquipListRow) -> Int {
        row.readers.readers?.files().count ?? row.row.writableMembers.count
    }

    /// The agents that read the row now.
    static func readerCount(_ row: EquipListRow) -> Int { row.toggles.filter(\.isOn).count }

    /// "2 folders · 4 agents read them".
    static func reviewLine(_ row: EquipListRow) -> String {
        let folders = folderCount(row), readers = readerCount(row)
        let pronoun = folders == 1 ? "it" : "them"
        return "\(NumberWording.plural(folders, "folder")) · \(NumberWording.plural(readers, "agent")) read \(pronoun)"
    }

    /// Every agent that loses one of `rows` when they go whole, hidden ones included, in registry order; the agents that read
    /// them now when a row has no readers map.
    static func losers(_ rows: [EquipListRow]) -> [String] {
        guard let registry = rows.first?.readers.registry else { return [] }
        var lost: Set<String> = []
        for row in rows {
            lost.formUnion(row.readers.losers(removing: Set(row.row.membersOfWritableCLIs)) ?? row.toggles.filter(\.isOn).map(\.cli.id))
        }
        return registry.filter { lost.contains($0.id) }.map(\.name)
    }

    /// The review's note: where the folders go (SpaceVibe's own trash, swept after 30 days, mutations.md), who loses them,
    /// and the way back.
    static func reviewNote(_ rows: [EquipListRow], kind: EquipKind) -> String {
        let folders = rows.map(folderCount).reduce(0, +)
        let go = folders == 1 ? "goes" : "go"
        let what = rows.count == 1 ? "it" : "them"
        let losers = losers(rows)
        let lose = losers.isEmpty ? "" : " \(CLINames.sentence(losers)) \(losers.count == 1 ? "loses" : "lose") \(what)."
        return "\(NumberWording.plural(folders, "folder")) \(go) to SpaceVibe’s own trash for 30 days.\(lose) ⌘Z brings \(what) back."
    }

    /// "Remove 3 Folders".
    static func removeTitle(_ rows: [EquipListRow]) -> String {
        "Remove \(NumberWording.plural(rows.map(folderCount).reduce(0, +), "Folder"))"
    }
}
