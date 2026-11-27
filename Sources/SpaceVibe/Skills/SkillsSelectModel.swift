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

        var canTick: Bool { self == .ok }

        /// The checkbox's tooltip when it is disabled.
        var help: String? {
            switch self {
            case .ok: nil
            case .plugin: "From a plugin: it can be opened, not removed"
            case .project: "Belongs to a project: change it in the project"
            case .counting: "Still counting sessions: it can be ticked in a moment"
            case .notRemovable: "SpaceVibe cannot remove this skill"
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
    /// Every folder the removal takes, counted once; nil when some ticked skill has no folder information.
    let folderTotal: Int?

    var ids: [String] { entries.map(\.id) }
    var count: Int { entries.count }
    var canRemove: Bool { !entries.isEmpty }

    // MARK: Which rows can be ticked

    static func tick(_ row: SkillsRankedRow) -> Tick {
        let item = row.item
        if item.row.isPlugin { return .plugin }
        if item.row.isProject { return .project }
        if item.isPending { return .counting }
        if item.row.writableMembers.isEmpty { return .notRemovable }
        return .ok
    }

    // MARK: The review

    /// `ticked` are the ids the page holds; an id that is not a row any more, or cannot be ticked, is left out. `registry` is
    /// every installed agent, hidden ones included: removing a folder takes it from every agent that reads it.
    static func make(_ ranked: SkillsRankedModel, ticked: Set<String>, registry: [CoreRegistryCLI]) -> SkillsSelectModel {
        let everyone = Set(registry.map(\.id))
        var entries: [Entry] = []
        var folders: Set<String> = []
        var allKnown = true
        for row in ranked.rows where ticked.contains(row.id) && tick(row).canTick {
            let sheet = EquipSheetState(mode: .remove, rowIDs: [row.id], ticked: everyone)
            var count: Int?
            var readers: Int?
            if let removal = EquipSheet.removal(sheet, rows: [row.item]), !removal.members.isEmpty {
                count = removal.members.count
                folders.formUnion(removal.members)
                readers = row.item.readers.fileReaders(removing: Set(removal.members))?.count
            } else {
                allKnown = false
            }
            entries.append(Entry(id: row.id, name: row.name, reach: row.reach, folders: count, readers: readers))
        }
        return SkillsSelectModel(entries: entries, folderTotal: allKnown && !entries.isEmpty ? folders.count : nil)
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
    /// folder to its own trash folder and Undo brings it back, so the macOS Trash is never named.
    var note: String? {
        guard !entries.isEmpty else { return nil }
        guard let folderTotal else {
            return "Their folders will be removed. Every agent that reads them loses the skill. Undo brings them back."
        }
        let pronoun = folderTotal == 1 ? "it" : "them"
        return "\(NumberWording.plural(folderTotal, "folder")) will be removed. Every agent that reads \(pronoun) loses the skill. "
            + "Undo brings \(pronoun) back."
    }

    /// "Remove 2 skills", "Remove 1 skill"; "Remove skills" while nothing is ticked (the button is then disabled).
    var removeTitle: String {
        entries.isEmpty ? "Remove skills" : "Remove \(NumberWording.plural(count, "skill"))"
    }
}
