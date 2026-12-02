import Foundation

/// Select mode of the Skills page (RS-T9; SP-R15, the mock's `skills-c-select`): which rows can be ticked, and what the review
/// panel says about the ticked ones before anything is removed. Pure: built from the ranked rows and the ticks the page keeps
/// in the Equip view state (`EquipViewState.ticked`), so the list's checkboxes, the review panel, the button and the write read
/// one value and cannot disagree.
///
/// A removal here is the sheet's removal with every agent ticked: `EquipSheet.removal` names exactly the folders that go (each
/// ticked skill's own folders and any link to the same files), and `RowReaders.fileReaders` names every agent that reads them.
/// The folder count and the reader count in the review are those two answers, and the write (`EquipPageState.removeEverywhere`)
/// is built from the same `EquipSheet.removal`, so what the review counts is what `loadout.removeMany` is given.
///
/// Removing a folder also takes every other skill that is a link to it (the core requires those members to be named and removes
/// them): the review names them on the row that causes it ("Also removes pdf-link"), counts them in the folder total and in the
/// button's number, and a skill whose removal would reach a member the core refuses (a project's link, a plugin's) cannot be
/// ticked, because the whole call would fail with nothing removed.
///
/// A folder that someone SpaceVibe does not know also reads (the Antigravity app and IDE read `~/.gemini/config/skills`) loses
/// the skill for them too: the note names them (`alsoReadBy`, from the same `EquipSheet.removal`), and the write passes them to
/// `loadout.removeMany`, which refuses such a folder unless they are named.
struct SkillsSelectModel: Equatable, Sendable {
    /// Whether a row can be ticked, and when it cannot, why.
    enum Tick: Equatable, Sendable {
        case ok
        /// A plugin owns it: it can be opened, never removed here.
        case plugin
        /// It belongs to a project: it is changed in the project.
        case project
        /// The first usage scan runs: the page does not write on a row it is still counting (`EquipListRow.isTickable`).
        case counting
        /// None of its folders may be written.
        case notRemovable
        /// Removing it would also remove a link to it that lives in a project: the core refuses, so it is not offered.
        case projectLink
        /// Removing it would also remove a plugin's member that shares its folder: the core refuses.
        case pluginLink

        var canTick: Bool { self == .ok }

        /// The checkbox's tooltip when it is disabled.
        var help: String? {
            switch self {
            case .ok: nil
            case .plugin: "From a plugin: it can be opened, not removed"
            case .project: "Belongs to a project: change it in the project"
            case .counting: "Still counting sessions: it can be ticked in a moment"
            case .notRemovable: "SpaceVibe cannot remove this skill"
            case .projectLink: "A project links to this skill: remove the link in the project first"
            case .pluginLink: "A plugin shares this skill\u{2019}s folder: remove the plugin instead"
            }
        }
    }

    /// One ticked skill of the review.
    struct Entry: Identifiable, Equatable, Sendable {
        let id: String
        let name: String
        /// The agent logo strip of the list row.
        let reach: [SkillsAgentReach]
        /// The folders that go with it, and the agents that read them; nil when the row has no folder information (the core sent
        /// no readers map for it).
        let folders: Int?
        let readers: Int?
        /// The names of the other skills this removal also takes (links to its folder under another name); empty when none.
        var alsoRemoves: [String] = []
        /// A write on this skill, started elsewhere, still runs.
        var isBusy = false

        /// "Also removes pdf-link", "Also removes a and b"; nil when the removal takes nothing else.
        var also: String? { alsoRemoves.isEmpty ? nil : PerCLISheetModel.alsoRemovesText(alsoRemoves) }

        /// "2 folders · 2 agents read them", "1 folder · 1 agent reads it"; "1 skill" without folder information.
        var fact: String {
            guard let folders, folders > 0 else { return "1 skill" }
            let folderText = NumberWording.plural(folders, "folder")
            guard let readers, readers > 0 else { return folderText }
            let object = folders == 1 ? "it" : "them"
            return "\(folderText) \u{00B7} \(NumberWording.plural(readers, "agent")) \(readers == 1 ? "reads" : "read") \(object)"
        }
    }

    /// The ticked skills that can be removed, in the list's order.
    let entries: [Entry]
    /// Every folder the removal takes, counted once, the folders of the links it also removes included; nil when some ticked skill
    /// has no folder information.
    let folderTotal: Int?
    /// How many skills beyond the ticked ones the removal takes (each linked skill once, even when two ticked skills reach it).
    var otherSkills = 0
    /// Who beyond the agents loses a skill with the removal ("the Antigravity app and IDE"), each once; empty when nobody does
    /// or some ticked skill has no folder information.
    var alsoReadBy: [String] = []

    var ids: [String] { entries.map(\.id) }
    var count: Int { entries.count }
    /// What will really go: the ticked skills and the linked ones they take along.
    var removeCount: Int { count + otherSkills }
    /// A write on a ticked skill, started elsewhere, still runs: Remove would start nothing.
    var isBusy: Bool { entries.contains(where: \.isBusy) }
    var canRemove: Bool { !entries.isEmpty && !isBusy }

    // MARK: Which rows can be ticked

    static func tick(_ row: SkillsRankedRow) -> Tick {
        let item = row.item
        if item.row.isPlugin { return .plugin }
        if item.row.isProject { return .project }
        if item.isPending { return .counting }
        if item.row.writableMembers.isEmpty { return .notRemovable }
        return reachBlock(row) ?? .ok
    }

    /// The agents whose removal of `item` counts: every installed agent, hidden ones included (removing a folder takes it from
    /// every agent that reads it).
    private static func everyone(_ item: EquipListRow) -> Set<String> { Set(item.readers.registry.map(\.id)) }

    /// The members of other skills that removing `item` from every agent takes along (empty without a readers map).
    static func reached(_ item: EquipListRow) -> [ItemReaders.Member] {
        guard let map = item.readers.readers, !map.elsewhere.isEmpty else { return [] }
        let sheet = EquipSheetState(mode: .remove, rowIDs: [item.id], ticked: everyone(item))
        guard let removal = EquipSheet.removal(sheet, rows: [item]) else { return [] }
        return EquipSheet.reached(removal.members, rows: [item])
    }

    /// Why removing the skill would be refused by the core because of what it takes along: `.projectLink` or `.pluginLink`; nil when
    /// nothing it takes along is refused. The page offers no Remove for such a skill, the panel's and the idle list's included.
    static func reachBlock(_ row: SkillsRankedRow) -> Tick? {
        let reached = reached(row.item)
        if reached.contains(where: { $0.refusal == .project }) { return .projectLink }
        if reached.contains(where: { $0.refusal == .plugin }) { return .pluginLink }
        return nil
    }

    // MARK: The review

    /// `ticked` are the ids the page holds; an id that is not a row any more, or cannot be ticked, is left out. `registry` is
    /// every installed agent, hidden ones included: removing a folder takes it from every agent that reads it.
    static func make(_ ranked: SkillsRankedModel, ticked: Set<String>, registry: [CoreRegistryCLI], busy: Set<String> = []) -> SkillsSelectModel {
        let everyone = Set(registry.map(\.id))
        struct Draft {
            let row: SkillsRankedRow
            let folders: Int?
            let readers: Int?
            let also: [String]
        }
        var drafts: [Draft] = []
        var folders: Set<String> = []
        var otherKeys: Set<String> = []
        var beyond: [String] = []
        var allKnown = true
        for row in ranked.rows where ticked.contains(row.id) && tick(row).canTick {
            let sheet = EquipSheetState(mode: .remove, rowIDs: [row.id], ticked: everyone)
            var count: Int?
            var readers: Int?
            var also: [String] = []
            if let removal = EquipSheet.removal(sheet, rows: [row.item]), !removal.members.isEmpty {
                count = removal.members.count
                folders.formUnion(removal.members)
                readers = row.item.readers.fileReaders(removing: Set(removal.members))?.count
                let reached = EquipSheet.reached(removal.members, rows: [row.item])
                also = EquipSheet.names(of: reached)
                otherKeys.formUnion(reached.map(\.rowKey))
                for who in removal.alsoReadBy where !beyond.contains(who) { beyond.append(who) }
            } else {
                allKnown = false
            }
            drafts.append(Draft(row: row, folders: count, readers: readers, also: also))
        }
        // One row without a readers map turns the whole removal into the per-agent fallback: nothing then says which folders go.
        let entries = drafts.map { draft in
            Entry(id: draft.row.id, name: draft.row.name, reach: draft.row.reach, folders: allKnown ? draft.folders : nil,
                  readers: allKnown ? draft.readers : nil, alsoRemoves: allKnown ? draft.also : [], isBusy: busy.contains(draft.row.id))
        }
        let tickedIDs = Set(entries.map(\.id))
        return SkillsSelectModel(entries: entries, folderTotal: allKnown && !entries.isEmpty ? folders.count : nil,
                                 otherSkills: allKnown ? otherKeys.subtracting(tickedIDs).count : 0, alsoReadBy: allKnown ? beyond : [])
    }

    // MARK: Words

    static let title = "Review removal"
    static let cancel = "Cancel"
    static let selectButton = "Select"
    static let doneButton = "Done"
    static let untickHelp = "Take out of the selection"

    /// "2 skills selected", "1 skill selected"; "Tick the skills to remove." with none.
    var subline: String {
        entries.isEmpty ? "Tick the skills to remove." : "\(NumberWording.plural(count, "skill")) selected"
    }

    /// The note under the rows. Nothing before a skill is ticked. The removal wording is the app's own: the core moves a removed
    /// folder to its own trash folder and Undo brings it back, so the macOS Trash is never named. Who beyond the agents reads a
    /// folder that goes is named after the agents ("…, and so do the Antigravity app and IDE").
    var note: String? {
        guard !entries.isEmpty else { return nil }
        guard let folderTotal else {
            // No readers map for some skill: the removal goes agent by agent over the agents the page shows, and the core's own
            // refusal names any other agent that still reads a file.
            return "The skills are removed from the agents shown here. Undo brings them back."
        }
        let pronoun = folderTotal == 1 ? "it" : "them"
        let beyond = alsoReadBy.isEmpty ? "" : ", and so do \(CLINames.sentence(alsoReadBy))"
        return "\(NumberWording.plural(folderTotal, "folder")) will be removed. Every agent that reads \(pronoun) loses the skill\(beyond). "
            + "Undo brings \(pronoun) back."
    }

    /// "Remove 2 skills" (what really goes, linked skills included), "Remove 1 skill"; "Remove skills" while nothing is ticked (the button is then disabled).
    var removeTitle: String {
        entries.isEmpty ? "Remove skills" : "Remove \(NumberWording.plural(removeCount, "skill"))"
    }

    static let busyHelp = "A change to one of these skills is still running."
    static let removeHelp = "Remove the ticked skills from every agent that reads them"

    /// The Remove button's tooltip: why it is disabled, or what it does.
    var removeButtonHelp: String { isBusy ? Self.busyHelp : canRemove ? Self.removeHelp : subline }
}
