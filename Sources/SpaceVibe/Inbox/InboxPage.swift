import Foundation

/// One thing an Inbox row offers, in the order its buttons sit (the reference mock's `actOf` in `src/c-inbox-equip.js`): Keep
/// first, then the finding's own fix. Keep and Stop Keeping act on one row at a time (RD40); Remove has a checkbox beside it
/// for the bulk `Remove N` (RD41).
enum InboxAction: Equatable, Sendable {
    case keep
    case stopKeeping
    /// `asks`: the item's file is read by more than one CLI (or who reads it is not known), so the removal names every reader
    /// first ("Inferred, not decided": Inbox Remove); otherwise it goes at once with Undo.
    case remove(title: String, asks: Bool)
    /// Balance: copy the item into the pinned CLI that lacks it.
    case addTo(cli: String, title: String)
    /// A failing Hook: the command goes to the clipboard.
    case copyCommand(String)
    /// A Rule that allows a whole tool: its verdict becomes Ask in the file it sits in.
    case changeToAsk
    /// A waiting session: its host app comes to the front (RD36, GW5).
    case showTerminal(pid: Int)
    /// A waiting session with no host app (tmux, screen, ssh): the same button, disabled (RD36).
    case terminalNotFound

    /// Stable within a row (`FrameRowAction.id`).
    var id: String {
        switch self {
        case .keep: "keep"
        case .stopKeeping: "unkeep"
        case .remove: "remove"
        case .addTo: "addTo"
        case .copyCommand: "copyCommand"
        case .changeToAsk: "changeToAsk"
        case .showTerminal, .terminalNotFound: "showTerminal"
        }
    }

    var title: String {
        switch self {
        case .keep: "Keep"
        case .stopKeeping: "Stop Keeping"
        case .remove(let title, _), .addTo(_, let title): title
        case .copyCommand: "Copy Command"
        case .changeToAsk: "Change to Ask"
        case .showTerminal: "Show Terminal"
        case .terminalNotFound: "Terminal app not found"
        }
    }

    var isDestructive: Bool { if case .remove = self { true } else { false } }
    var isEnabled: Bool { self != .terminalNotFound }

    /// Keep and Stop Keeping are the quiet button beside the finding's own fix (the mock's `.rb.q`, RD46).
    var isQuiet: Bool { self == .keep || self == .stopKeeping }

    /// Keep and Stop Keeping share ⌘K (a row has one of them); Remove, Add to, Change to Ask, Copy Command and Show Terminal
    /// take the frame's shared row shortcuts (RD-R16).
    var shortcut: FrameShortcut? {
        switch self {
        case .keep, .stopKeeping: FrameShortcut("k")
        case .remove: .remove
        case .addTo: .addTo
        case .changeToAsk: .changeToAsk
        case .copyCommand: .copyCommand
        case .showTerminal, .terminalNotFound: .showTerminal
        }
    }
}

/// What a finding is about, as its row's kind tile and the panel's title tile draw it: the sidebar icon of the page the
/// finding comes from (mock D13, the `KIND` table of `src/pages/inbox.mjs`).
enum InboxKind: Equatable, Sendable {
    case hook, skill, subagent, rule, window, session

    init(_ kind: CoreKind) {
        switch kind {
        case .skill: self = .skill
        case .agent: self = .subagent
        case .hook: self = .hook
        }
    }

    var icon: FrameIcon {
        switch self {
        case .hook: .hooks
        case .skill: .skills
        case .subagent: .subagents
        case .rule: .rules
        case .window: .limits
        case .session: .activity
        }
    }

    var word: String {
        switch self {
        case .hook: "Hook"
        case .skill: "Skill"
        case .subagent: "Subagent"
        case .rule: "Rule"
        case .window: "Limit"
        case .session: "Session"
        }
    }
}

/// One agent tile of a finding row's strip (mock S53, S60): an agent that has the item, or, on a Balance row, the agent that
/// cannot read it (dimmed).
struct InboxAgent: Equatable, Sendable {
    let id: String
    let name: String
    var isMissing = false
}

/// One Inbox row as the page draws it. Pure: every string is decided here, so the tests read what the user reads.
struct InboxRowModel: Identifiable, Equatable, Sendable {
    let finding: InboxFinding
    let kind: InboxKind
    /// The name; a Hook's script or a Rule's text is drawn in mono.
    let title: String
    let isMono: Bool
    /// Kind, where, when: the row's spoken line, and what the search reads.
    let sub: String
    /// The evidence in a few words ("Never ran", "2 failures in 7 days"): spoken and searched.
    let evidence: String
    /// The one grey fact at the row's right (mock S53: "Dead", "Never ran", "36 sessions", "17 errors", "Wide allow",
    /// "77% left", "Waiting").
    let fact: String
    /// The row's agent strip: who has the item, or who a Balance finding says cannot read it.
    let agents: [InboxAgent]
    /// A Clean up row: it has a checkbox and counts in `Remove N` (RD40). Never on a kept row.
    let isRemovable: Bool
    let isKept: Bool
    let actions: [InboxAction]

    var id: String { finding.id }

    /// What the toolbar's search reads: the drawn name, sub-line and evidence, and the subject's own name, description,
    /// command and path.
    var searchFields: [String?] {
        var fields: [String?] = [title, sub, evidence]
        switch finding.subject {
        case .row(let row), .balance(let row, _, _), .failingHook(let row, _): fields += row.searchFields
        case .rule(let rule, let file): fields += [rule.rule, InboxWording.settingsFile(file)]
        case .window: break
        case .session(let session): fields += [session.title, session.project]
        }
        return fields
    }
}

/// A job's head and rows (RD-R4): severity once at the head, `Select N Suggested` on Clean up only.
struct InboxGroupModel: Identifiable, Equatable, Sendable {
    let job: InboxJob
    let severity: GroupSeverity
    let rows: [InboxRowModel]
    /// The rows the head's pick ticks: every removable row of the group (each one is suggested by definition, RD26).
    let suggested: [String]

    var id: InboxJob { job }
    var title: String { job.title }

    /// The glyph that leads the head (mock S52): Balance is information, never a warning.
    var mark: FindingSeverityMark {
        switch severity {
        case .critical: .critical
        case .attention: .attention
        case .none: .info
        }
    }
}

/// The hero tile (mock S64, D45): the count of open findings ("Need you"), nil while it is counted; the sub-line says how
/// many of them are only information (S51), or "Clear".
struct InboxHero: Equatable, Sendable {
    let value: String?
    let label: String
    let unit: String
    let sub: String
}

/// One job tile, which is also the list's filter (mock S62, D47): Clean up, Control, Watch. Balance has none (S51).
struct InboxJobTile: Equatable, Sendable, Identifiable {
    let job: InboxJob
    /// Nil while the hero is counted.
    let value: String?
    let unit: String
    let sub: String

    var id: InboxJob { job }

    /// The jobs that have a tile, in order.
    static let jobs: [InboxJob] = [.cleanUp, .control, .watch]

    var icon: FrameIcon {
        switch job {
        case .cleanUp: .trash
        case .control: .rules
        case .watch, .balance: .limits
        }
    }
}

/// The band at the top of the list (RD-R13 scanning and error).
enum InboxBanner: Equatable, Sendable {
    case scanning
    /// Sources the Inbox needs could not be read and nothing was read before: the store's sentence.
    case failed(String)
    /// Some CLI folders could not be read: every figure of theirs is Unmeasurable, not zero (the mock's `codexUnread`).
    case unreadable(names: [String], paths: [String])

    var title: String {
        switch self {
        case .scanning: "Reading your CLI folders and usage logs…"
        case .failed: "Unmeasurable"
        case .unreadable(let names, _): "\(CLINames.sentence(names)) \(names.count == 1 ? "folder" : "folders") could not be read"
        }
    }

    var detail: String? {
        switch self {
        case .scanning: nil
        case .failed(let sentence): sentence
        case .unreadable(let names, let paths):
            "\(CLINames.sentence(paths)) could not be read, so every \(CLINames.sentence(names)) figure is Unmeasurable here, not zero."
        }
    }
}

/// The header's button: none while scanning or with nothing to remove from, otherwise `Remove N` (RD-R2: the primary carries
/// the real number, FE-D3), disabled at zero.
enum InboxPrimary: Equatable, Sendable {
    case hidden
    case remove(count: Int)

    /// "Remove 104" once rows are ticked; at zero the header's disabled `Select` (mock S47).
    var title: String? {
        guard case .remove(let count) = self else { return nil }
        if count == 0 { return FrameHeaderButton.selectTitle }
        return "Remove \(NumberWording.count(count))"
    }
}

/// Everything the Inbox shows for one world and one page state (RD-R4, RD-R13; mock `src/pages/inbox.mjs`). Pure: the views
/// draw it, the tests read it. The hero and the job tiles count every open finding, and the sidebar reads the same
/// `FrameWorld.figure(for: .inbox)` (AR3), so the two cannot disagree; the job filter, the agent pick and the search narrow
/// only the list.
struct InboxPage: Equatable, Sendable {
    let hero: InboxHero
    /// Clean up, Control, Watch (mock S62); none while the read failed.
    let tiles: [InboxJobTile]
    /// The job tile that filters the list, nil for every job (mock `inbox-filter`).
    let only: InboxJob?
    /// The `All agents` pick, a shown CLI id; nil for every agent.
    let cli: String?
    /// The band above the list; an unreadable folder's band leaves the groups showing.
    let banner: InboxBanner?
    let groups: [InboxGroupModel]
    let kept: [InboxRowModel]
    let showsKept: Bool
    let primary: InboxPrimary
    /// The ticked removable rows among those shown, in page order: what `Remove N` takes.
    let ticked: [String]
    /// False while scanning or failed: the list is skeleton rows or nothing.
    let showsList: Bool
    /// The toolbar's search hides every open and kept row while there are some: "No findings match" with Clear Search.
    let isSearchMiss: Bool
    /// Every open finding, before the filters: the hero's count and the "of N" of a filtered head.
    let openCount: Int

    /// What the toolbar's search finds.
    static let searchItems = "findings"

    /// The open rows in page order.
    var rows: [InboxRowModel] { groups.flatMap(\.rows) }
    /// The rows the arrow keys walk and RD44 selects the first of: the open rows, then the kept ones while shown; none while
    /// scanning or failed, when no list is drawn.
    var order: [String] { showsList ? rows.map(\.id) + (showsKept ? kept.map(\.id) : []) : [] }
    /// Nothing open, and the page is not scanning or failed (mock `inbox-clear`).
    var isClear: Bool { showsList && openCount == 0 }

    /// The list card's head: "Needs you · by job", or "Control only · 4 of 12" while a job tile filters it.
    var listTitle: String {
        guard let only else { return "Needs you · by job" }
        let shown = groups.first { $0.job == only }?.rows.count ?? 0
        return "\(only.title) only · \(NumberWording.count(shown)) of \(NumberWording.count(openCount))"
    }

    func row(_ id: String?) -> InboxRowModel? {
        guard let id else { return nil }
        return rows.first { $0.id == id } ?? kept.first { $0.id == id }
    }

    /// - `figure`: `FrameWorld.figure(for: .inbox)` with the store's loading and failed sources.
    /// - `failure`: the store's sentence for a failed source, shown when `figure` is `.failed`.
    /// - `hasHost`: whether a session pid has a host app to bring forward (`HostAppResolver`), so a missing one is drawn
    ///   disabled before it is pressed.
    /// - `only`, `cli`, `query`: the job tile, the agent pick and the toolbar's search; the groups, the kept rows and what
    ///   `Remove N` takes keep only the rows they let through, while the hero and the tiles count every open finding (AR3).
    init(world: FrameWorld, figure: PageFigure, failure: String? = nil, ticked: Set<String> = [], showsKept: Bool = false,
         only: InboxJob? = nil, cli: String? = nil, hasHost: (Int) -> Bool = { _ in true },
         query: FrameSearchQuery = FrameSearchQuery(""), now: Date) {
        let wording = InboxWording(world: world, now: now)
        let everyOpen = world.findings.map { wording.row($0, kept: false, hasHost: hasHost) }
        let everyKept = world.keptFindings.map { wording.row($0, kept: true, hasHost: hasHost) }
        let scope = world.shownScope(cli)
        let keeps = { (row: InboxRowModel) in scope.map { id in row.agents.contains { $0.id == id } } ?? true }
        let open = query.filter(everyOpen.filter { keeps($0) && (only == nil || $0.finding.job == only) }, fields: \.searchFields)
        let keptRows = query.filter(everyKept.filter(keeps), fields: \.searchFields)
        self.only = only
        self.cli = scope
        openCount = everyOpen.count
        groups = Findings.groups(world.findings).compactMap { group in
            let rows = open.filter { $0.finding.job == group.job }
            guard !rows.isEmpty else { return nil }
            return InboxGroupModel(job: group.job, severity: group.job == .balance ? .none : GroupSeverity(group.severity), rows: rows,
                                   suggested: group.job == .cleanUp ? rows.filter(\.isRemovable).map(\.id) : [])
        }
        kept = keptRows
        self.showsKept = showsKept && !keptRows.isEmpty
        let removable = open.filter(\.isRemovable).map(\.id)
        self.ticked = removable.filter(ticked.contains)

        let count = everyOpen.count
        switch figure {
        case .pending:
            hero = InboxHero(value: nil, label: "Need you", unit: "", sub: "Reading your agent folders")
            tiles = InboxJobTile.jobs.map { InboxJobTile(job: $0, value: nil, unit: "", sub: "Waiting") }
            banner = .scanning
            showsList = false
        case .failed:
            hero = InboxHero(value: nil, label: "Need you", unit: "", sub: "Unmeasurable")
            tiles = []
            banner = .failed(failure ?? "SpaceVibe could not read your agent folders.")
            showsList = false
        default:
            let information = everyOpen.filter { $0.finding.job == .balance }.count
            let sub = count == 0 ? "Clear"
                : information > 0 ? "\(NumberWording.count(information)) \(information == 1 ? "is" : "are") information, not a warning"
                : "Each one needs a decision"
            hero = InboxHero(value: NumberWording.count(count), label: "Need you", unit: count == 1 ? "finding" : "findings", sub: sub)
            tiles = InboxJobTile.jobs.map { job in Self.tile(job, rows: everyOpen.filter { $0.finding.job == job }) }
            banner = wording.unreadable
            showsList = true
        }
        primary = showsList && !everyOpen.isEmpty ? .remove(count: self.ticked.count) : .hidden
        // Rows were listed before the search (open ones, or kept ones while shown) and it hides them all.
        let listedBefore = !everyOpen.isEmpty || (showsKept && !everyKept.isEmpty)
        isSearchMiss = showsList && !query.isEmpty && listedBefore && open.isEmpty && (self.showsKept ? keptRows.isEmpty : true)
    }

    /// A job tile's figure and sub-line from the open findings of that job (mock: "5 items, 2 dead · 3 never ran",
    /// "4 findings, 2 hooks · 2 rules", "2 findings, 1 window · 1 waiting").
    static func tile(_ job: InboxJob, rows: [InboxRowModel]) -> InboxJobTile {
        let n = rows.count
        func part(_ count: Int, _ one: String, _ many: String) -> String? {
            count > 0 ? "\(NumberWording.count(count)) \(count == 1 ? one : many)" : nil
        }
        let parts: [String?]
        switch job {
        case .cleanUp:
            let dead = rows.filter { if case .row(let row) = $0.finding.subject { row.status == .dead } else { false } }.count
            parts = [part(dead, "dead", "dead"), part(n - dead, "never ran", "never ran")]
        case .control:
            let hooks = rows.filter { $0.kind == .hook }.count
            parts = [part(hooks, "hook", "hooks"), part(n - hooks, "rule", "rules")]
        case .watch, .balance:
            let windows = rows.filter { $0.kind == .window }.count
            parts = [part(windows, "window", "windows"), part(n - windows, "waiting", "waiting")]
        }
        let sub = parts.compactMap { $0 }.joined(separator: " · ")
        let unit = job == .cleanUp ? (n == 1 ? "item" : "items") : (n == 1 ? "finding" : "findings")
        return InboxJobTile(job: job, value: NumberWording.count(n), unit: unit, sub: sub.isEmpty ? "Nothing here" : sub)
    }
}

extension GroupSeverity {
    init(_ severity: FindingSeverity) {
        switch severity {
        case .critical: self = .critical
        case .attention: self = .attention
        case .info: self = .none
        }
    }
}
