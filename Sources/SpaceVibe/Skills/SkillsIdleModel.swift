import Foundation

/// What the Skills panel holds while nothing is selected (RS-T7; SP-R9, ND3, ND6, ND9; the mock's `skills-c-idle` right half):
/// two task lists, "Never ran" (keep or remove each skill, or say why not) and "Worth adding" (add a much-used skill to the
/// agents that cannot read it), and a link to every skill that is missing somewhere. Pure: built from the ranked model
/// (`SkillsRankedModel`: the rows, their order and the worth-adding and ready-to-decide rules live there) and the Keep list, so the
/// panel, its buttons and the tests read one value.
///
/// Nothing here writes. Keep, Remove and Add call the writes the selected-skill panel calls (`EquipPageState.keep`,
/// `openSheet(.remove…)`, `press` and `add`), never a path of their own.
struct SkillsIdleModel: Sendable {
    /// What a never-ran row offers.
    enum Decision: Hashable, Sendable {
        /// Why SpaceVibe does not change a read-only skill.
        enum Why: Hashable, Sendable {
            case plugin, project
            /// Neither, but none of its folders is one SpaceVibe may write.
            case noFolder
        }

        /// Ready to decide: the buttons "Keep" and "Remove".
        case decide
        /// Added in the last 24 hours: too new to judge, no buttons.
        case tooNew
        /// SpaceVibe does not change it, for the reason given.
        case readOnly(Why)
        /// The person kept it: it stays and is not suggested again.
        case kept

        /// The quiet mark in place of the buttons; nil where the buttons show.
        var mark: String? {
            switch self {
            case .decide: nil
            case .tooNew: "Too new"
            case .readOnly: "Read-only"
            case .kept: "Kept"
            }
        }

        /// The mark's meaning, for its tooltip and VoiceOver.
        var help: String? {
            switch self {
            case .decide: nil
            case .tooNew: "Added recently: too new to judge"
            case .readOnly(.plugin): "Owned by a plugin: SpaceVibe does not change it"
            case .readOnly(.project): "Belongs to a project: SpaceVibe does not change it"
            case .readOnly(.noFolder): "None of its folders is one SpaceVibe may change"
            case .kept: "Kept: SpaceVibe does not suggest removing it"
            }
        }
    }

    /// One "Never ran" row.
    struct NeverRan: Identifiable, Sendable {
        let row: SkillsRankedRow
        let decision: Decision
        /// "added 41 days ago", when the core gave a first-seen time.
        let added: String?
        /// Why Remove is disabled on a row ready to decide: the removal would also take a member the core refuses (a link in a
        /// project, a plugin's). Nil when Remove works.
        var removeBlock: String?

        var id: String { row.id }
        var name: String { row.name }
        var agents: [AgentLogo] { row.reach.map { AgentLogo(cli: $0.cli, isLit: $0.reach.isLit, help: $0.help) } }
        var spoken: String {
            ([name, "never used"] + [added, decision.help ?? "ready to decide", removeBlock].compactMap { $0 }).joined(separator: ", ")
        }
    }

    /// One "Worth adding" row.
    struct Worth: Identifiable, Sendable {
        /// The id of the menu's "All k agents" line.
        static let allID = "all"

        let row: SkillsRankedRow
        /// The agents the skill can be copied into now: those that cannot read it and have a folder of their own for it (the
        /// panel's per-agent Add, `SkillPanelModel.action`), in the page's order.
        let targets: [CLIIdentity]

        var id: String { row.id }
        var name: String { row.name }
        var agents: [AgentLogo] { row.reach.map { AgentLogo(cli: $0.cli, isLit: $0.reach.isLit, help: $0.help) } }
        /// "36 sessions".
        var sessions: String { NumberWording.plural(row.total, "session") }
        /// With one target the button names it and adds directly; with more it opens the menu. No target, no button.
        var hasMenu: Bool { targets.count > 1 }
        var buttonTitle: String? {
            switch targets.count {
            case 0: nil
            case 1: "Add to \(targets[0].name)"
            default: "Add to"
            }
        }
        /// The menu's lines: each agent, then "All k agents". Empty with fewer than two targets.
        var menu: [MenuPanelEntry] {
            guard hasMenu else { return [] }
            return targets.map { MenuPanelEntry(id: $0.id, title: $0.name, lead: .cli($0)) }
                + [MenuPanelEntry(id: Self.allID, title: "All \(targets.count) agents")]
        }
        /// The agents a menu pick adds to: one agent's id, or every target for "All k agents".
        func targets(forPick pick: String) -> [CLIIdentity] {
            pick == Self.allID ? targets : targets.filter { $0.id == pick }
        }
        var spoken: String { "\(name), \(sessions), \(buttonTitle ?? "cannot be added")" }
    }

    /// Never ran skills, in the list's order (the tile's count: plugin and project skills included).
    let neverRan: [NeverRan]
    /// Worth-adding skills, most used first (the tile's count).
    let worth: [Worth]
    /// Every skill some shown agent cannot read, whatever its sessions.
    let missingSomewhere: Int
    /// The first usage scan runs: the two lists are not known yet.
    let isCounting: Bool

    static let neverRanTitle = "Never used"
    static let worthTitle = "Worth adding"
    static let neverRanEmpty = "Nothing to decide."
    static let worthEmpty = "Nothing to add."
    static let counting = "Counting sessions\u{2026}"

    /// "4 skills".
    static func countText(_ n: Int) -> String { NumberWording.plural(n, "skill") }

    var neverRanCount: String { isCounting ? "" : Self.countText(neverRan.count) }
    var worthCount: String { isCounting ? "" : Self.countText(worth.count) }

    /// What a section says in place of rows: nothing when it has rows.
    var neverRanLine: String? { isCounting ? Self.counting : neverRan.isEmpty ? Self.neverRanEmpty : nil }
    var worthLine: String? { isCounting ? Self.counting : worth.isEmpty ? Self.worthEmpty : nil }

    /// The link under "Worth adding": only when more skills are missing somewhere than the list holds.
    var seeAll: String? {
        guard missingSomewhere > worth.count else { return nil }
        return missingSomewhere == 1 ? "See the 1 skill that is missing somewhere"
            : "See all \(NumberWording.count(missingSomewhere)) skills that are missing somewhere"
    }

    static func make(_ ranked: SkillsRankedModel, kept: Set<String>, now: Date) -> SkillsIdleModel {
        let never = ranked.rows.filter(\.isNeverRan).map { row -> NeverRan in
            let decided = decision(row, kept: kept)
            return NeverRan(row: row, decision: decided,
                            added: row.item.row.firstSeen.map { DayWording.added(secondsAgo: now.timeIntervalSince($0)) },
                            removeBlock: decided == .decide ? SkillsSelectModel.reachBlock(row)?.help : nil)
        }
        let worth = ranked.rows.filter(\.isWorthAdding).map { row -> Worth in
            let targets = row.reach.filter { $0.reach == .missing && SkillPanelModel.action(row.item, cli: $0.cli.id) == .add }.map(\.cli)
            return Worth(row: row, targets: targets)
        }
        return SkillsIdleModel(neverRan: never, worth: worth, missingSomewhere: ranked.counts.missingSomewhere, isCounting: ranked.isCounting)
    }

    /// Which mark or buttons a never-ran row gets. A skill the page calls ready to decide (never ran, writable, not kept, not new)
    /// gets the buttons; otherwise the first reason it cannot be decided: a plugin's or a project's, kept, too new, else nothing writable.
    static func decision(_ row: SkillsRankedRow, kept: Set<String>) -> Decision {
        if row.item.row.isPlugin { return .readOnly(.plugin) }
        if row.item.row.isProject { return .readOnly(.project) }
        if kept.contains(row.id) { return .kept }
        if row.isRecentlyAdded { return .tooNew }
        return row.isReadyToDecide ? .decide : .readOnly(.noFolder)
    }
}
