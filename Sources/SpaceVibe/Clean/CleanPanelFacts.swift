import Foundation

/// What Clean's right panel says for the selected row (mock `detail()` in `src/pages/clean.mjs`, C6 to C10, S101) and for
/// the review in select mode (S102). Pure: every word and figure comes from `clean.scan`, the rows and the world.
enum CleanPanelFacts {
    /// One row of the panel's "Lives in" block: the agent, then the folder or file.
    struct Place: Equatable, Sendable {
        let cli: String
        let name: String
        let path: String
    }

    /// One log bucket (mock C3): "30 days", "1,284 files", its share of the largest bucket, "438 MB".
    struct Bucket: Equatable, Sendable {
        let days: Int
        let files: String
        let share: Double
        let size: String
        let isCurrent: Bool
    }

    // MARK: The selected row

    static func agentRow(_ row: CleanRowModel, world: FrameWorld) -> CleanPlan.AgentRow? {
        world.clean.agentRows.first { $0.id == row.id }
    }

    static func logRow(_ row: CleanRowModel, world: FrameWorld) -> CleanPlan.LogRow? { world.clean.logs.first { $0.id == row.id } }

    static func cacheRow(_ row: CleanRowModel, world: FrameWorld) -> CleanPlan.CacheRow? { world.clean.caches.first { $0.id == row.id } }

    /// "Skill · never ran · editable", "Hook · Stop · dead · global", "Logs · older than 30 days · moved to the Trash",
    /// "Cache · Claude Code · in use".
    static func subLine(_ row: CleanRowModel, world: FrameWorld, now: Date) -> String {
        switch row.kind {
        case .skill, .subagent:
            guard let agent = agentRow(row, world: world) else { return row.kind.word }
            let state = agent.row.status == .dead ? "dead"
                : row.isFresh ? (InboxWording(world: world, now: now).added(agent.row) ?? "added in the last day") : "never ran"
            let place = agent.readOnly.map(readOnlyWord) ?? "editable"
            return "\(row.kind.word) · \(state) · \(place)"
        case .hook:
            guard let agent = agentRow(row, world: world) else { return "Hook" }
            let hook = agent.row.hooks.first
            let state = agent.row.status == .dead ? "dead" : "never ran"
            let scope = hook?.scope == .project ? "project" : "global"
            return ["Hook", hook?.event, state, scope].compactMap { $0 }.joined(separator: " · ")
        case .logs:
            guard let log = logRow(row, world: world) else { return "Logs · measuring" }
            if log.isUnreadable { return "Logs · size unknown" }
            if log.isLocked { return "Logs · in use" }
            return "Logs · older than \(log.ageDays) days · moved to the Trash"
        case .cache:
            guard let cache = cacheRow(row, world: world) else { return "Cache" }
            return "Cache · \(world.cliName(cache.cli)) · \(cache.isLocked ? "in use" : "rebuilt when needed")"
        }
    }

    static func readOnlyWord(_ readOnly: CleanPlan.ReadOnly) -> String {
        switch readOnly {
        case .plugin: "from a plugin · read-only"
        case .project: "project item · read-only"
        case .hookNotWritten: "read-only"
        }
    }

    /// The description: the item's own, or what Clean knows about the row's kind (mock `prose`).
    static func prose(_ row: CleanRowModel, world: FrameWorld) -> String? {
        switch row.kind {
        case .skill, .subagent:
            guard let agent = agentRow(row, world: world) else { return nil }
            if let readOnly = agent.readOnly {
                let word = row.kind.word.lowercased()
                return switch readOnly {
                case .plugin: "This \(word) comes from a plugin, so it can be opened here but not moved. Remove the plugin to take it away."
                case .project: "This \(word) belongs to a project, so Clean leaves it where it is."
                case .hookNotWritten: "SpaceVibe edits only Claude Code hooks, so Clean leaves this one where it is."
                }
            }
            let description = agent.row.items.first { !$0.description.isEmpty }?.description
            return description
        case .hook:
            guard let agent = agentRow(row, world: world) else { return nil }
            if agent.readOnly != nil { return "SpaceVibe edits only Claude Code hooks, so Clean leaves this one where it is." }
            let why = agent.row.status == .dead
                ? "The script this hook points at no longer exists, so it can never run."
                : "This hook did not run in the logs SpaceVibe read."
            return "\(why) Removing it edits the settings file and moves no files; Undo brings it back."
        case .logs:
            return "The session logs of this agent, found by age. Logs of a running session stay, and a moved log keeps its usage totals."
        case .cache:
            return cacheRow(row, world: world).flatMap { cacheWords[$0.cache.id] }
        }
    }

    /// What each allowlisted cache holds and what its loss costs, in the words of the allowlist's sources (clean.md "Cache
    /// allowlist"). A cache id the shell does not know gets no description.
    static let cacheWords: [String: String] = [
        "claude:cache": "The changelog and the model catalogs. Claude Code refreshes them in the background.",
        "claude:shell-snapshots": "The shell aliases and functions the Bash tool applies. Claude Code removes them on a clean exit.",
        "claude:session-env": "Environment details of each session. Nothing you see depends on them.",
        "claude:debug": "Debug logs of each session, written while debug logging is on.",
        "claude:image-cache": "Images saved by Claude Code 2.1.274 and earlier.",
        "claude:statsig": "A folder older Claude Code versions wrote. It is no longer used.",
        "claude:todos": "A folder older Claude Code versions wrote. It is no longer used.",
        "codex:cache": "Connector and app directory caches and the remote plugin catalog. Codex downloads them again when it needs them.",
        "codex:shell_snapshots": "Shell snapshots that Codex keeps for 3 days and rebuilds.",
    ]

    /// The stats row (mock `stats`): Size and Added for an item, Size and Runs for a Hook, Size and Files for logs, Size and
    /// Entries for a cache. A size that cannot be measured reads "Unknown", never a guess (C7).
    static func stats(_ row: CleanRowModel, world: FrameWorld, now: Date) -> [PanelStat] {
        let size: PanelStat = {
            switch row.size {
            case .figure:
                let parts = NumberWording.megabyteParts(row.bytes ?? 0)
                return PanelStat(label: "Size", figure: parts.figure, unit: parts.unit)
            case .quiet(let word): return PanelStat(label: "Size", figure: word, unit: "")
            case .pending: return PanelStat(label: "Size", figure: NumberWording.missing, unit: "")
            }
        }()
        switch row.kind {
        case .skill, .subagent:
            guard let agent = agentRow(row, world: world) else { return [size] }
            if agent.readOnly != nil {
                return [size, PanelStat(label: "Sessions", figure: NumberWording.count(agent.row.total), unit: "sessions")]
            }
            guard let seen = agent.row.firstSeen else { return [size] }
            let (figure, unit) = age(secondsAgo: now.timeIntervalSince(seen))
            return [size, PanelStat(label: "Added", figure: figure, unit: unit)]
        case .hook:
            guard let agent = agentRow(row, world: world) else { return [size] }
            let runs = agent.row.hooks.first.flatMap { agent.row.cell($0.cli.rawValue).count }
            return [size, PanelStat(label: "Runs", figure: runs.map(NumberWording.count) ?? NumberWording.missing, unit: "runs")]
        case .logs:
            guard let log = logRow(row, world: world), !log.isUnreadable else {
                return [size, PanelStat(label: "Files", figure: "Unknown", unit: "")]
            }
            return [size, PanelStat(label: "Files", figure: NumberWording.count(log.files), unit: "logs")]
        case .cache:
            guard let cache = cacheRow(row, world: world) else { return [size] }
            return [size, PanelStat(label: "Entries", figure: NumberWording.count(cache.cache.entries), unit: "entries")]
        }
    }

    /// "41" "days ago", "2" "hours ago": how long ago SpaceVibe first saw the item.
    static func age(secondsAgo: TimeInterval) -> (String, String) {
        let seconds = max(0, secondsAgo)
        let days = Int(seconds / 86_400)
        if days >= 1 { return (NumberWording.count(days), days == 1 ? "day ago" : "days ago") }
        let hours = Int(seconds / 3_600)
        if hours >= 1 { return (NumberWording.count(hours), hours == 1 ? "hour ago" : "hours ago") }
        return ("<1", "hour ago")
    }

    /// The "Lives in" block's head (mock `a-head`): "Agent · Folder" for an item, "Lives in · File" for a Hook, "Lives in ·
    /// Folder" for a cache. Logs show their buckets instead.
    static func placesHead(_ row: CleanRowModel) -> (String, String)? {
        switch row.kind {
        case .skill: ("Agent", "Folder")
        case .subagent: ("Agent", "File")
        case .hook: ("Lives in", "File")
        case .cache: ("Lives in", "Folder")
        case .logs: nil
        }
    }

    static func places(_ row: CleanRowModel, world: FrameWorld) -> [Place] {
        switch row.kind {
        case .skill, .subagent:
            guard let agent = agentRow(row, world: world) else { return [] }
            return row.agents.compactMap { cli in
                agent.row.items.first { $0.cli.rawValue == cli.id }.map { Place(cli: cli.id, name: cli.name, path: CleanRows.path($0.path)) }
            }
        case .hook:
            guard let hook = agentRow(row, world: world)?.row.hooks.first else { return [] }
            return [Place(cli: hook.cli.rawValue, name: world.cliName(hook.cli.rawValue), path: CleanRows.path(hook.file))]
        case .cache:
            guard let cache = cacheRow(row, world: world) else { return [] }
            return [Place(cli: cache.cli, name: world.cliName(cache.cli), path: CleanRows.path(cache.cache.path))]
        case .logs:
            return []
        }
    }

    /// The log buckets (mock C3), each nested in the one before, the age the list shows marked.
    static func buckets(_ row: CleanRowModel, world: FrameWorld) -> [Bucket] {
        guard let log = logRow(row, world: world), !log.isUnreadable else { return [] }
        let largest = log.buckets.map(\.bytes).max() ?? 0
        return log.buckets.map { bucket in
            Bucket(days: bucket.olderThanDays, files: NumberWording.plural(bucket.files, "file"),
                   share: largest > 0 ? Double(bucket.bytes) / Double(largest) : 0, size: NumberWording.megabytes(bucket.bytes),
                   isCurrent: bucket.olderThanDays == log.ageDays)
        }
    }

    /// The amber note: a lock in the core's words (C6), an unmeasurable size (C7), an item too new to judge (C9).
    static func note(_ row: CleanRowModel, world: FrameWorld) -> String? {
        switch row.hold {
        case .locked(let lock):
            let activity = lock.reason == .sessions ? " Stopping a session is done in Activity." : ""
            return CleanWording.sentence(lock.message) + activity
        case .unknown:
            return "Part of this folder cannot be read, so SpaceVibe cannot measure it and leaves it where it is. It never guesses a size."
        case .readOnly, nil:
            return row.isFresh ? "Added in the last day, too little history to judge, so it starts unselected." : nil
        }
    }

    /// The filled button (S101): equipment says what leaves the agents ("Remove Folder", "Remove 2 Folders", "Remove
    /// Subagent", "Remove Hook"), logs and caches "Move to Trash". Nil: a read-only row has no action group (C8).
    static func primaryTitle(_ row: CleanRowModel, world: FrameWorld) -> String? {
        switch row.kind {
        case .skill:
            guard let agent = agentRow(row, world: world), agent.readOnly == nil else { return nil }
            let folders = Set(agent.row.items.filter { agent.row.writableMembers.contains($0.id) }.map(\.path)).count
            return folders > 1 ? "Remove \(NumberWording.count(folders)) Folders" : "Remove Folder"
        case .subagent:
            return agentRow(row, world: world)?.readOnly == nil ? "Remove Subagent" : nil
        case .hook:
            return agentRow(row, world: world)?.readOnly == nil ? "Remove Hook" : nil
        case .logs, .cache:
            return "Move to Trash"
        }
    }

    /// The secondary button beside a disabled move (C6): "In Use by 1 Session", which opens Activity; only for a lock held by
    /// sessions.
    static func inUseTitle(_ row: CleanRowModel) -> String? {
        guard case .locked(let lock) = row.hold, lock.reason == .sessions, !lock.sessionIDs.isEmpty else { return nil }
        return "In Use by \(NumberWording.plural(lock.sessionIDs.count, "Session"))"
    }

    /// Where Reveal in Finder points: the item's folder, the hook's settings file, the logs folder, the cache folder.
    static func revealPath(_ row: CleanRowModel, world: FrameWorld) -> String? {
        switch row.kind {
        case .skill, .subagent: agentRow(row, world: world)?.row.items.first?.path
        case .hook: agentRow(row, world: world)?.row.hooks.first?.file
        case .logs: logRow(row, world: world).map { CleanRows.logsFolder($0.cli, world: world) }
        case .cache: cacheRow(row, world: world)?.cache.path
        }
    }
}

/// Select mode's review (mock `review`, `reviewMix`; S101, S102): what goes to the macOS Trash and what is removed from the
/// agents, each with its count and size, one filled button and Cancel. The two places are two journal entries, undone by one
/// Undo (`FrameWrite.clean`).
struct CleanReview: Equatable, Sendable {
    enum Form: Equatable, Sendable { case none, trash, equipment, mixed }

    struct Item: Equatable, Sendable, Identifiable {
        let id: String
        let name: String
        let isMono: Bool
        let agents: [CleanRowModel.Agent]
        let line: String
        let size: String
    }

    let form: Form
    let title: String
    let subLine: String
    let trash: [Item]
    let equipment: [Item]
    let trashBytes: Int64
    let equipmentBytes: Int64
    /// What can be cleaned and is not selected (mock "Stays").
    let staysBytes: Int64
    let note: String?
    let buttonTitle: String

    var count: Int { trash.count + equipment.count }

    static let trashNote = "Logs of a running session stay. The disk gets the space back when you empty the Trash. Undo (⌘Z) puts everything back."
    static let equipmentNote = "Equipment stays in SpaceVibe's own trash for 30 days. Undo (⌘Z) puts it back."
    /// Mock S102 says "Undo (⌘Z) twice"; the write is one Undo for both entries (`FrameWrite.clean`), so once.
    static let mixedNote = "Logs and caches free their space when you empty the macOS Trash. Equipment stays in SpaceVibe's own trash "
        + "for 30 days. Undo (⌘Z) puts both back."

    init(page: CleanPage, world: FrameWorld) {
        let ticked = Set(page.ticked)
        let rows = page.rows.filter { ticked.contains($0.id) }
        let plan = world.clean
        let trashRows = rows.filter { $0.group != .equipment }
        let equipmentRows = rows.filter { $0.group == .equipment }
        trash = trashRows.map { row in
            let line: String
            if let log = plan.logs.first(where: { $0.id == row.id }) {
                line = "\(NumberWording.plural(log.files, "file")) · older than \(log.ageDays) days"
            } else if let cache = plan.caches.first(where: { $0.id == row.id }) {
                line = NumberWording.plural(cache.cache.entries, "entry", "entries")
            } else {
                line = row.kind.word
            }
            return Item(id: row.id, name: row.title, isMono: row.isMono, agents: row.agents, line: line,
                        size: NumberWording.megabytes(row.bytes ?? 0))
        }
        equipment = equipmentRows.map { row in
            Item(id: row.id, name: row.title, isMono: row.isMono, agents: row.agents, line: row.kind.word,
                 size: row.kind == .hook ? "No files" : NumberWording.megabytes(row.bytes ?? 0))
        }
        trashBytes = trashRows.compactMap(\.bytes).reduce(0, +)
        equipmentBytes = equipmentRows.compactMap(\.bytes).reduce(0, +)
        staysBytes = max(0, page.cleanableBytes - page.selectedBytes)
        let total = trash.count + equipment.count
        let items = NumberWording.plural(total, "item")
        switch (trash.isEmpty, equipment.isEmpty) {
        case (true, true):
            form = .none
            title = "Review before cleaning"
            subLine = "Tick the items to clean"
            note = nil
            buttonTitle = "Clean"
        case (false, true):
            form = .trash
            title = "Review before moving"
            subLine = "\(items) selected"
            note = Self.trashNote
            buttonTitle = "Move \(NumberWording.count(total)) to Trash"
        case (true, false):
            form = .equipment
            title = "Review before removing"
            subLine = "\(items) selected"
            note = Self.equipmentNote
            buttonTitle = "Remove \(NumberWording.plural(total, "Item"))"
        case (false, false):
            form = .mixed
            title = "Review before cleaning"
            subLine = "\(items) selected · they go to 2 places"
            note = Self.mixedNote
            buttonTitle = "Clean \(NumberWording.plural(total, "Item"))"
        }
    }

    /// A list head's right end: "3 items · 778 MB".
    static func headCount(_ count: Int, bytes: Int64) -> String {
        "\(NumberWording.plural(count, "item")) · \(NumberWording.megabytes(bytes))"
    }
}

/// The bands over the list (RD-R13 scanning and error, RD-R17 Honesty), drawn as the shared stale banner.
enum CleanBanner: Equatable, Sendable {
    /// `clean.scan` could not be read and nothing was read before: the core's sentence.
    case failed(String)
    /// A later scan failed: the rows are the last ones read.
    case rescanFailed(String)
    /// Some CLI folders could not be read: their figures are Unknown, not zero.
    case unreadable(names: [String], paths: [String])
    /// The usage scan's problems (an unreadable usage archive): the logs Clean moved are not counted.
    case usage([String])
    /// `clean.scan`'s problems: what Clean could not settle, such as the staging folder of an interrupted move.
    case stranded([String])

    /// The one line the banner shows.
    var text: String {
        switch self {
        case .failed(let sentence): sentence
        case .rescanFailed(let sentence): "Showing the last measurement. \(CleanWording.sentence(sentence))"
        case .unreadable(let names, let paths):
            "\(CLINames.sentence(paths)) could not be read, so every \(CLINames.sentence(names)) size is Unknown here, not zero."
        case .usage(let problems), .stranded(let problems): problems.map(CleanWording.sentence).joined(separator: " ")
        }
    }

    /// A failure the user can retry: Try Again.
    var retries: Bool {
        switch self {
        case .failed, .rescanFailed, .unreadable: true
        case .usage, .stranded: false
        }
    }
}

/// The progress of a running move, in the review: the share, the words, and Cancel while logs or caches move. A removal of
/// equipment alone has no file to stop before, so it offers no Cancel.
struct CleanMoveBand: Equatable, Sendable {
    let share: Double
    let text: String
    let isCancelling: Bool
    let canCancel: Bool

    static let removingOnly = "Removing to SpaceVibe's trash…"

    /// `reading` archives the usage of the picked logs first (CL-R3), then `moving` renames; before the first note, nothing.
    init(progress: CoreCleanProgress?, selectedBytes: Int64, isCancelling: Bool, canCancel: Bool = true) {
        self.isCancelling = isCancelling
        self.canCancel = canCancel
        guard let progress, progress.total > 0 else {
            share = 0
            text = canCancel ? "Starting…" : Self.removingOnly
            return
        }
        share = Double(progress.done) / Double(progress.total)
        if progress.phase == "reading" {
            text = "Keeping the usage of \(NumberWording.count(progress.done)) of \(NumberWording.plural(progress.total, "log"))"
        } else {
            text = "Moving \(NumberWording.count(progress.done)) of \(NumberWording.plural(progress.total, "file")) · "
                + "\(NumberWording.megabytes(progress.bytes)) of \(NumberWording.megabytes(max(selectedBytes, progress.bytes)))"
        }
    }

    /// The button's percent: only once files move.
    static func percent(_ progress: CoreCleanProgress?) -> Int? {
        guard let progress, progress.phase == "moving", progress.total > 0 else { return nil }
        return Int((Double(progress.done) / Double(progress.total) * 100).rounded(.down))
    }

    /// "Moving 58%", "Moving…".
    static func buttonTitle(_ progress: CoreCleanProgress?) -> String {
        percent(progress).map { "Moving \($0)%" } ?? "Moving…"
    }
}
