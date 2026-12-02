import Foundation

/// Who reads one row and from where, from `loadout.rows`' readers map (`folders`, each member's `folder` and `realPath`;
/// inventory.md "Readers map"). The core never guesses and the shell only derives: via (RD31), the files of a row (D53)
/// and who loses the item (RD-R11). Port of the core's own proof of the rules (`readersOf`, `losersOf`, `filesOf`, `viaOf`
/// in `core/internal/inventory/readers-map_test.go`).
struct ItemReaders: Equatable, Sendable {
    struct Member: Equatable, Sendable {
        let id: String
        /// The path of the member's folder (for a Hook, its file).
        let folder: String
        /// The member's path with every link followed. A Hook is its own unit: its file holds other Hooks too.
        let realPath: String
        /// The member is a link (owner `link`): removing it takes only the link.
        let isLink: Bool
        /// The CLIs that read the member: its folder's readers plus those of every folder with the same real path.
        let readBy: [String]
        /// The readers of the member's own folder entry and its owner, for via: a link folder is judged as spelled.
        let folderReadBy: [String]
        let folderOwner: String
        /// The row the member belongs to (`CoreInventoryItem.key`; a Hook's own id) and the name that row shows.
        let rowKey: String
        let name: String
        /// Why the core would refuse to remove this member (`removeMany` 403: a project's or a plugin's), nil when it may go.
        let refusal: Refusal?
        /// Who else reads the member's folder and is not an agent SpaceVibe knows (`CoreReadersFolder.alsoReadBy`, also of a
        /// folder with the same real path): "the Antigravity app and IDE" for `~/.gemini/config/skills`. They lose the
        /// skill when the member goes, so every surface that can remove it names them first.
        var alsoReadBy: [String] = []

        /// The two refusals `loadout.removeMany` makes before it writes: a member under a project folder, and a plugin's.
        enum Refusal: Equatable, Sendable { case project, plugin }

        /// `FrameRow.writableMembers`' rule: a member the app's writes may take is removable, or the user's own outside any
        /// project (the Codex skills of `~/.agents/skills` are not `removable` only for the v5 methods).
        static func refusalFor(removable: Bool, owner: String, scope: CoreInventoryScope, project: String?) -> Refusal? {
            if removable || (!FrameRow.isPluginOwner(owner) && scope == .global && project == nil) { return nil }
            return scope == .project ? .project : .plugin
        }
    }

    /// In the row's order.
    let members: [Member]
    /// Members of other rows that reach the file of a row member that is not a link: a link under another name (its
    /// `SKILL.md` has no name, so it is named after its folder) or the same folder spelled another way. Removing that file
    /// leaves them dangling, so the engine takes them along and refuses unless their readers are named (`expandRemoval`
    /// over every member in core/internal/mutate/member-removal.go). They never count as the row's own copies.
    let elsewhere: [Member]

    init(members: [Member], elsewhere: [Member] = []) {
        self.members = members
        self.elsewhere = elsewhere
    }

    /// Nil when a member names no folder of the table: a core before the readers map, or a folder it did not list. The
    /// answers are then unknown, never a guess. `loadoutItems` are every item of `loadout.rows` (`items` and `extraItems`),
    /// where the members of other rows that share a file with this one are found.
    init?(row: FrameRow, folders: [CoreReadersFolder], loadoutItems: [CoreInventoryItem] = []) {
        self.init(row: row, index: Index(folders: folders, loadoutItems: loadoutItems))
    }

    /// The same answers from a table indexed once (`Index`): what `FrameWorld` uses, so a row costs its own members and the
    /// items that share its files, not a walk of the whole table per row.
    init?(row: FrameRow, index: Index) {
        var built: [Member] = []
        for item in row.items {
            guard let path = item.folder, let realPath = item.realPath, let folder = index.folder(at: path) else { return nil }
            built.append(Member(id: item.id, folder: path, realPath: realPath, isLink: item.owner == "link", readBy: index.readers(at: path),
                                folderReadBy: folder.readBy, folderOwner: folder.ownedBy, rowKey: item.key, name: item.name,
                                refusal: Member.refusalFor(removable: item.removable, owner: item.owner, scope: item.scope, project: item.project),
                                alsoReadBy: index.alsoReadBy(at: path)))
        }
        for hook in row.hooks {
            guard let path = hook.folder, let folder = index.folder(at: path) else { return nil }
            built.append(Member(id: hook.id, folder: path, realPath: "hook:\(hook.id)", isLink: false, readBy: index.readers(at: path),
                                folderReadBy: folder.readBy, folderOwner: folder.ownedBy, rowKey: hook.key, name: hook.event,
                                refusal: Member.refusalFor(removable: hook.removable, owner: hook.owner, scope: hook.scope, project: hook.project)))
        }
        guard !built.isEmpty else { return nil }
        let rowIDs = Set(row.items.map(\.id))
        let files = Set(row.items.filter { $0.owner != "link" }.compactMap(\.realPath))
        var others: [Member] = []
        for item in index.items(sharing: files) where !rowIDs.contains(item.id) {
            guard let realPath = item.realPath, let path = item.folder, let folder = index.folder(at: path) else { return nil }
            others.append(Member(id: item.id, folder: path, realPath: realPath, isLink: item.owner == "link", readBy: index.readers(at: path),
                                 folderReadBy: folder.readBy, folderOwner: folder.ownedBy, rowKey: item.key, name: item.name,
                                 refusal: Member.refusalFor(removable: item.removable, owner: item.owner, scope: item.scope, project: item.project),
                                 alsoReadBy: index.alsoReadBy(at: path)))
        }
        members = built
        elsewhere = others
    }

    /// `loadout.rows`' readers map and items, looked up by path. Built once per table: `FrameWorld` keeps one, so the per-row
    /// answers (`ItemReaders(row:index:)`) do not rebuild the folder lookup or walk every item for each row.
    struct Index: Sendable {
        /// The first folder of the table at each path.
        private let byPath: [String: CoreReadersFolder]
        /// Each path's readers: those of every folder with that folder's path or real path, in table order.
        private let readersByPath: [String: [String]]
        /// Each path's readers beyond the registry (`alsoReadBy`), gathered the same way; absent when there are none.
        private let alsoByPath: [String: [String]]
        /// Every item with a real path, by that path, with its place in `loadoutItems`.
        private let itemsByRealPath: [String: [(offset: Int, item: CoreInventoryItem)]]

        init(folders: [CoreReadersFolder], loadoutItems: [CoreInventoryItem]) {
            let byPath = Dictionary(folders.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
            var withPath: [String: [Int]] = [:], withRealPath: [String: [Int]] = [:]
            for (offset, folder) in folders.enumerated() {
                withPath[folder.path, default: []].append(offset)
                withRealPath[folder.realPath, default: []].append(offset)
            }
            var readersByPath: [String: [String]] = [:], alsoByPath: [String: [String]] = [:]
            for (path, folder) in byPath {
                // The folders a walk of the table in order would meet: same path or same real path as this one.
                let offsets = Set((withPath[folder.path] ?? []) + (withRealPath[folder.realPath] ?? [])).sorted()
                var out: [String] = [], also: [String] = []
                for offset in offsets {
                    for cli in folders[offset].readBy where !out.contains(cli) { out.append(cli) }
                    if let who = folders[offset].alsoReadBy, !who.isEmpty, !also.contains(who) { also.append(who) }
                }
                readersByPath[path] = out
                if !also.isEmpty { alsoByPath[path] = also }
            }
            var items: [String: [(offset: Int, item: CoreInventoryItem)]] = [:]
            for (offset, item) in loadoutItems.enumerated() {
                if let realPath = item.realPath { items[realPath, default: []].append((offset, item)) }
            }
            self.byPath = byPath
            self.readersByPath = readersByPath
            self.alsoByPath = alsoByPath
            itemsByRealPath = items
        }

        func folder(at path: String) -> CoreReadersFolder? { byPath[path] }

        func readers(at path: String) -> [String] { readersByPath[path] ?? [] }

        func alsoReadBy(at path: String) -> [String] { alsoByPath[path] ?? [] }

        /// The items whose real path is one of `realPaths`, in the table's order.
        func items(sharing realPaths: Set<String>) -> [CoreInventoryItem] {
            realPaths.flatMap { itemsByRealPath[$0] ?? [] }.sorted { $0.offset < $1.offset }.map(\.item)
        }
    }

    /// The members a CLI reads the row from. A CLI can read it from several folders: turning it off removes every one.
    func members(readBy cli: String) -> Set<String> {
        Set(members.filter { $0.readBy.contains(cli) }.map(\.id))
    }

    /// What removing `chosen` takes away: a link only itself; any other member its file, so every member with the same real
    /// path goes too, links included (they would dangle), in this row or `elsewhere`, as the engine does.
    func expand(_ chosen: Set<String>) -> Set<String> {
        let all = members + elsewhere
        var out = chosen
        for member in all where chosen.contains(member.id) && !member.isLink {
            out.formUnion(all.filter { $0.realPath == member.realPath }.map(\.id))
        }
        return out
    }

    /// Every CLI of `clis` that reads the row, or a link `elsewhere` to its file, and ends up with nothing of it once
    /// `removed` is gone (RD-R11: the button counts every CLI that loses the item; a hidden CLI still counts, "Show
    /// guard"). A CLI left with a dangling link loses, as the engine says when it refuses. `removed` is taken as given:
    /// pass it through `expand` first.
    func losers(removing removed: Set<String>, among clis: [String]) -> [String] {
        clis.filter { cli in
            let read = members(readBy: cli).union(elsewhere.filter { $0.readBy.contains(cli) }.map(\.id))
            return !read.isEmpty && read.isSubset(of: removed)
        }
    }

    /// Every CLI of `clis` that reads one of the files `removed` takes, the members `elsewhere` included: the readers the
    /// engine names when it refuses a removal that does not name them all (`loadout.removeFrom` 409). A Hook is its own file.
    func fileReaders(removing removed: Set<String>, among clis: [String]) -> [String] {
        let read = Set((members + elsewhere).filter { removed.contains($0.id) }.flatMap(\.readBy))
        return clis.filter(read.contains)
    }

    /// Who beyond the agents loses the item when `removed` goes (pass it through `expand` first): the `alsoReadBy` of every
    /// member it takes, each once, in the readers map's order. The removal names them before the press and passes them to
    /// `loadout.removeMany`, which refuses it otherwise.
    func alsoReadBy(removing removed: Set<String>) -> [String] {
        var out: [String] = []
        for member in members + elsewhere where removed.contains(member.id) {
            for who in member.alsoReadBy where !out.contains(who) { out.append(who) }
        }
        return out
    }

    /// The members of other rows that `removed` takes along (pass it through `expand` first), in the readers map's order: the
    /// skills a person did not pick that the same removal also deletes (a link to the picked folder under another name).
    func reachedOtherRows(_ removed: Set<String>) -> [Member] { elsewhere.filter { removed.contains($0.id) } }

    /// The removal reaches members of other rows: `loadout.removeFrom` names CLIs of this row only, so such a removal is
    /// refused unless it goes through `loadout.removeMany` with those member ids too.
    func reachesOtherRows(_ removed: Set<String>) -> Bool { elsewhere.contains { removed.contains($0.id) } }

    /// The CLIs whose folders give `cli` the row, when none of the folders it reads the row from is its own (RD31): such a
    /// logo is not a toggle and shows "via". Nil when `cli` has its own copy or does not read the row.
    func via(_ cli: String) -> [String]? {
        var owners: [String] = []
        for member in members where member.folderReadBy.contains(cli) {
            if member.folderOwner == cli { return nil }
            if !owners.contains(member.folderOwner) { owners.append(member.folderOwner) }
        }
        return owners.isEmpty ? nil : owners
    }

    /// The files of the row: the distinct real paths of the members not removed. D53 counts these, not lit logos.
    func files(excluding removed: Set<String> = []) -> Set<String> {
        Set(members.filter { !removed.contains($0.id) }.map(\.realPath))
    }

    /// Turning a CLI off removes every member it reads the row from, with the members that share their file.
    func turningOff(_ cli: String) -> Set<String> { expand(members(readBy: cli)) }

    /// Turning `cli` off would delete the row's last file, so its logo is not a toggle and `Remove…` is the explicit action
    /// (D53).
    func isLastCopy(turningOff cli: String) -> Bool {
        let removed = turningOff(cli)
        return !removed.isEmpty && files(excluding: removed).isEmpty
    }
}

/// An answer that needs the readers map: known, or not known because the core sent no map for this row.
enum ReadersAnswer<Value: Equatable & Sendable>: Equatable, Sendable {
    case known(Value)
    case unknown

    var value: Value? {
        if case .known(let value) = self { return value }
        return nil
    }
}
