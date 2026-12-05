import Foundation

/// The Rules page's view state that is not in the route (AR3): the filter pill, the agent pick, select mode and its ticks. The
/// selected file is the route's selection (`RulesFileRow.id`).
struct RulesViewState: Equatable, Sendable {
    var filter = RulesFileFilter.all
    /// The agent dropdown: nil is All agents; Claude Code's id keeps the files only; another agent's id keeps its read-only row.
    var cli: String?
    /// Rule rows ticked in the panel's select mode (`RulesRuleRow.id`), all of the one file shown.
    var ticked: Set<String> = []
    var isSelecting = false
}

/// The filter pills (`pill('All files · 5')` …, mock S39): every file, the files with a wide allow, and one per kind of file.
enum RulesFileFilter: CaseIterable, Hashable, Sendable {
    case all, wide, global, shared, local

    var title: String {
        switch self {
        case .all: "All files"
        case .wide: "With wide allows"
        case .global: "Global"
        case .shared: "Shared"
        case .local: "Local"
        }
    }

    func keeps(_ file: RulesFileRow) -> Bool {
        switch self {
        case .all: true
        case .wide: file.wide > 0
        case .global: file.file.scope == .global
        case .shared: file.file.scope == .project
        case .local: file.file.scope == .local
        }
    }
}

/// One capability of a file (`.rl-cap`, mock D19, F-E1): the engine's cell (`rules.snapshot` `grid`) and whether its dropdown
/// may be used.
struct RulesCapabilityRow: Identifiable, Equatable, Sendable {
    let cell: CoreCapabilityCell
    /// False for a Mixed cell (the engine refuses it) and for a file that cannot be read or does not parse.
    let isEditable: Bool

    var id: CoreCapability { cell.capability }
    var label: String { cell.label }
    var isMixed: Bool { cell.state == .mixed }
    /// The dropdown's verdict; nil for no rule and for Mixed.
    var selection: CoreVerdict? { CoreVerdict(rawValue: cell.state.rawValue) }

    /// The cell's word in the grid (`.rl-cap small`): the engine's label shortened as the mock draws it ("Read", "Run").
    var shortLabel: String {
        switch cell.capability {
        case .read: "Read"
        case .edit: "Edit"
        case .run: "Run"
        case .network: "Network"
        case .push: "Push"
        case .secrets: "Secrets"
        }
    }

    /// "Opened by the wide allow Read" when a wide allow of another capability's tool reaches this cell (a bare `Read` opens
    /// Secrets, a bare `Bash` opens Push and deploy, F-E1) and the cell reads Allow; nil otherwise.
    var openedBy: String? {
        guard cell.state == .allow, cell.capability == .secrets || cell.capability == .push,
              let wide = cell.rules.first(where: { $0.verdict == .allow && WholeToolRule.isWide($0) }) else { return nil }
        return "Opened by the wide allow \(wide.rule)"
    }
}

/// One rule of a file, in the panel (`.rl-rules li`).
struct RulesRuleRow: Identifiable, Equatable, Sendable {
    let rule: CoreRule
    /// The file and the rule's text, never its verdict (`rowIDs`): a verdict change, or its Undo, keeps the row ticked.
    let id: String

    /// The row ids of one file's rules, in order: `<scope>:<dir>:<rule>`. A hand-edited file can hold one text under two
    /// verdicts; the later ones add `#<verdict>` so no two rows share an id.
    static func rowIDs(_ rules: [CoreRule], in file: FrameScope) -> [String] {
        var seen: Set<String> = []
        return rules.map { rule in
            let base = "\(file.scope.rawValue):\(file.dir ?? ""):\(rule.rule)"
            defer { seen.insert(base) }
            return seen.contains(base) ? "\(base)#\(rule.verdict.rawValue)" : base
        }
    }

    static func rows(_ rules: [CoreRule], in file: FrameScope) -> [RulesRuleRow] {
        zip(rules, rowIDs(rules, in: file)).map { RulesRuleRow(rule: $0, id: $1) }
    }

    /// An allow that opens a whole tool (the engine's `wide`, mock D18): the amber `Wide` badge. A bare MCP tool name is never
    /// one: the engine never flags it.
    var isWideAllow: Bool { rule.verdict == .allow && WholeToolRule.isWide(rule) }
}

/// One rule file of Claude Code (`.rl-list li`, mock S39): each file stands alone, nothing is merged.
struct RulesFileRow: Identifiable, Equatable, Sendable {
    let file: FrameScope
    /// "Global", or the project's name.
    let name: String
    /// "all projects", "shared" or "local".
    let scopeWord: String
    /// The file as the page names it in toasts and the Add Rule sheet: `~/.claude/settings.json`,
    /// `payments-web/.claude/settings.local.json`.
    let fileName: String
    /// The path the panel's sub-line shows: `~/.claude/settings.json`, `.claude/settings.json` under a project.
    let shownPath: String
    /// The file's rules in the order the core lists them.
    let rules: [RulesRuleRow]
    let capabilities: [RulesCapabilityRow]
    /// The file cannot be read or does not parse: its counts are unknown and nothing on it is written.
    let problem: String?
    let isReadable: Bool

    var id: String { Self.id(file) }
    var isWritable: Bool { problem == nil }

    func count(_ verdict: CoreVerdict) -> Int? { isReadable ? rules.filter { $0.rule.verdict == verdict }.count : nil }
    var total: Int? { isReadable ? rules.count : nil }
    var wideRules: [RulesRuleRow] { rules.filter(\.isWideAllow) }
    var wide: Int { wideRules.count }

    /// "Global · all projects" or "spacevibe-academy · shared".
    var label: String { file == .global ? "Global" : "\(name) \u{00B7} \(scopeWord)" }

    /// `global`, `project:<dir>`, `local:<dir>`: the route's selection for this file.
    static func id(_ file: FrameScope) -> String { file == .global ? "global" : "\(file.scope.rawValue):\(file.dir ?? "")" }

    /// The file a selection names; nil for a read-only agent's row or none.
    static func file(id: String?) -> FrameScope? {
        guard let id else { return nil }
        if id == "global" { return .global }
        for scope in [CoreRuleScope.project, .local] where id.hasPrefix("\(scope.rawValue):") {
            return FrameScope(scope: scope, dir: String(id.dropFirst(scope.rawValue.count + 1)))
        }
        return nil
    }
}

/// Another agent's rules, shown read only (`.rl-codex-list`, mock S42): Codex's summary, or a CLI with no reading.
struct RulesReadOnlyRow: Identifiable, Equatable, Sendable {
    let page: RulesReadOnlyPage

    var id: String { Self.id(page.cli.id) }
    var name: String { page.cli.name }

    static func id(_ cli: String) -> String { "cli:\(cli)" }
}

/// The hero row's figures (`heroTile`, three `tileB`, mock D18, S82): nil while the global file is read.
struct RulesFigures: Equatable, Sendable {
    /// Wide allows in every file: the hero (= `FrameWorld.figure(for: .rules)`).
    var wide: Int?
    /// "Read in 2 files · Edit in 1": each tool a wide allow opens, with the files it is opened in.
    var wideWhere = ""
    /// Every rule of the files listed, and "5 ask · 5 deny".
    var rules: Int?
    var askDeny = ""
    /// The files listed, and "1 global · 4 project".
    var files: Int?
    var filesSplit = ""
    /// Codex's command rules (`rules/*.rules`), nil when Codex is not reported or its rules were not read.
    var codexRules: Int?
    var codexSub = ""
    /// Whether the core reports Codex with rules.
    var hasCodex = false
}

/// What the Rules page draws below the header.
enum RulesPhase: Equatable, Sendable {
    /// The global file has not been read yet: skeleton rows and the reading foot.
    case loading
    /// The global file could not be read and nothing was read before: the failed card alone.
    case failed(String)
    case normal
}

/// Everything the Rules page shows, derived from the store's readings and the page's view state (the dark mock's
/// `pages/rules.mjs`). Pure (AR3), so the tests drive it.
struct RulesListModel: Equatable {
    /// The one agent whose rules SpaceVibe writes.
    static let editableCLI = "claude"

    let phase: RulesPhase
    /// The last refresh of the global file failed; the rows are the reading before it.
    var isStale = false
    let figures: RulesFigures
    let view: RulesViewState
    let query: FrameSearchQuery
    /// The dropdown's agents: Claude Code and every other agent the core reports with rules.
    let agents: [CoreRegistryCLI]
    /// Agents the core reports that have no rules support: the card foot names them (mock S38, S41).
    let unsupported: [String]
    let projects: [RulesProject]

    /// Every file listed, and those the pill, the agent pick and the search leave.
    let files: [RulesFileRow]
    let visibleFiles: [RulesFileRow]
    let readOnly: [RulesReadOnlyRow]
    let visibleReadOnly: [RulesReadOnlyRow]
    /// Every wide allow of the files listed, with its file: the idle panel (`railIdle`).
    let wideAllows: [(rule: RulesRuleRow, file: RulesFileRow)]

    /// The route's selection: a file, a read-only agent, or nothing (the idle panel).
    let selection: String?

    static func == (a: RulesListModel, b: RulesListModel) -> Bool {
        a.phase == b.phase && a.isStale == b.isStale && a.figures == b.figures && a.view == b.view && a.files == b.files
            && a.visibleFiles == b.visibleFiles && a.readOnly == b.readOnly && a.selection == b.selection && a.query == b.query
    }

    // MARK: Reading

    /// The ids the list shows, in order: the files, then the read-only agents.
    var visibleIDs: [String] { visibleFiles.map(\.id) + visibleReadOnly.map(\.id) }

    /// The file the panel shows; nil for a read-only agent or nothing selected.
    var shown: RulesFileRow? { files.first { $0.id == selection } }
    var shownReadOnly: RulesReadOnlyRow? { readOnly.first { $0.id == selection } }

    func filterCount(_ filter: RulesFileFilter) -> Int { files.filter(filter.keeps).count }

    /// The shown file's rules the search leaves (the hero, the counts and the grid count every rule).
    var rows: [RulesRuleRow] { (shown?.rules ?? []).filter { query.matches([$0.rule.rule]) } }
    var capabilities: [RulesCapabilityRow] { shown?.capabilities ?? [] }
    var file: FrameScope { shown?.file ?? .global }
    var fileName: String { shown?.fileName ?? Self.fileName(.global, projects: projects) }
    var isWritable: Bool { phase == .normal && (shown?.isWritable ?? false) }

    func row(_ id: String?) -> RulesRuleRow? { rows.first { $0.id == id } }

    /// The ticked rules among those shown: what `Remove N Rules` takes, all from the one file shown.
    var removal: [CoreRule] { isWritable && view.isSelecting ? rows.filter { view.ticked.contains($0.id) }.map(\.rule) : [] }

    /// Select mode needs a file whose rules may be written.
    var canSelect: Bool { isWritable && !(shown?.rules.isEmpty ?? true) }

    var isSearchMiss: Bool { phase == .normal && !query.isEmpty && visibleFiles.isEmpty && visibleReadOnly.isEmpty }

    /// The card foot: "Cursor CLI and OpenCode: rules not supported yet"; nil when every agent reported has rules.
    var unsupportedLine: String? {
        guard !unsupported.isEmpty else { return nil }
        let names = unsupported.count == 1 ? unsupported[0]
            : unsupported.dropLast().joined(separator: ", ") + " and " + unsupported[unsupported.count - 1]
        return "\(names): rules not supported yet"
    }

    /// The agent dropdown's label: "All agents", or the agent picked.
    var agentTitle: String { view.cli.flatMap { id in agents.first { $0.id == id }?.name } ?? "All agents" }

    // MARK: Building

    @MainActor
    static func from(_ store: FrameStore, view: RulesViewState, selection: String?, query: FrameSearchQuery = FrameSearchQuery(""),
                     now: Date = Date()) -> RulesListModel {
        let world = store.world(now: now)
        var list = RulesListModel(world: world, states: store.states, selection: selection, view: view,
                                  figure: world.figure(for: .rules, loading: store.loading, failed: store.failedEmpty), query: query)
        if case .failed = store.states[.rules(.global)], store.snapshot.rules[.global] != nil { list.isStale = true }
        return list
    }

    init(world: FrameWorld, states: [FrameSource: FrameSourceState], selection: String?, view: RulesViewState, figure: PageFigure,
         query: FrameSearchQuery = FrameSearchQuery("")) {
        self.view = view
        self.query = query
        self.selection = selection
        let snapshot = world.snapshot
        let global = snapshot.rules[.global].flatMap { $0.scope == .global ? $0 : nil }
        let projects = RulesScopes.projects(from: global?.projectDirs ?? [])
        self.projects = projects

        let claude = world.clis.first { $0.id == Self.editableCLI }
        let others = world.clis.filter { $0.id != Self.editableCLI && $0.supports.rule }
        agents = (claude.map { [$0] } ?? []) + others
        unsupported = world.clis.filter { !$0.supports.rule }.map(\.name)
        readOnly = others.map { RulesReadOnlyRow(page: RulesReadOnlyPage.of($0, global: global, state: states[.rules(.global)])) }

        if global != nil {
            phase = .normal
        } else if case .failed(let message) = states[.rules(.global)] {
            phase = .failed(message)
        } else {
            phase = .loading
        }

        // Global first, then each project's Shared and Local file that exists or could not be read (FrameWorld's file order).
        let listed: [FrameScope] = global == nil ? [] : [.global] + projects.flatMap { [FrameScope.shared($0.dir), .local($0.dir)] }
        files = listed.compactMap { file -> RulesFileRow? in
            guard let reading = snapshot.rules[file], reading.scope == file.scope, reading.dir == file.dir else { return nil }
            let broken = reading.notReadable || !reading.problems.isEmpty
            guard file == .global || reading.exists || broken else { return nil }
            return Self.fileRow(file, reading: reading, projects: projects)
        }

        let wide = files.flatMap { file in file.wideRules.map { (rule: $0, file: file) } }
        wideAllows = wide
        figures = Self.figures(files: files, wide: wide, figure: figure, codex: others.first { $0.id == RulesReadOnlyPage.codexID },
                               global: global)

        let showsFiles = view.cli == nil || view.cli == Self.editableCLI
        visibleFiles = showsFiles ? files.filter { file in
            view.filter.keeps(file) && (query.isEmpty || query.matches([file.name, file.fileName] + file.rules.map(\.rule.rule)))
        } : []
        visibleReadOnly = readOnly.filter { row in
            (view.cli == nil || view.cli == row.page.cli.id) && view.filter == .all && query.matches([row.name])
        }
    }

    static func fileRow(_ file: FrameScope, reading: CoreRulesSnapshot, projects: [RulesProject]) -> RulesFileRow {
        let name = fileName(file, projects: projects)
        let broken = reading.notReadable || !reading.problems.isEmpty
        let editable = RulesSnapshot(reading)
        let own = reading.rules.filter { $0.scope == file.scope && $0.dir == file.dir }
        return RulesFileRow(
            file: file,
            name: file == .global ? "Global" : projectName(file, projects: projects),
            scopeWord: file == .global ? "all projects" : file.scope == .local ? "local" : "shared",
            fileName: name,
            shownPath: file == .global ? name : ".claude/settings\(file.scope == .local ? ".local" : "").json",
            rules: RulesRuleRow.rows(own, in: file),
            capabilities: reading.grid.map { RulesCapabilityRow(cell: $0, isEditable: editable.isEditable($0)) },
            problem: broken ? (reading.problems.first ?? "\(name) could not be read, so its rules are unknown, not empty.") : nil,
            isReadable: !reading.notReadable)
    }

    static func figures(files: [RulesFileRow], wide: [(rule: RulesRuleRow, file: RulesFileRow)], figure: PageFigure,
                        codex: CoreRegistryCLI?, global: CoreRulesSnapshot?) -> RulesFigures {
        var out = RulesFigures()
        out.hasCodex = codex != nil
        if case .count(let n, _) = figure { out.wide = n }
        out.wideWhere = wideWhere(wide.map { (tool: $0.rule.rule.tool ?? $0.rule.rule.rule, file: $0.file.id) })
        guard global != nil else { return out }
        let readable = files.filter(\.isReadable)
        let all = readable.flatMap(\.rules)
        out.rules = all.count
        out.askDeny = "\(NumberWording.count(all.filter { $0.rule.verdict == .ask }.count)) ask \u{00B7} "
            + "\(NumberWording.count(all.filter { $0.rule.verdict == .deny }.count)) deny"
        out.files = files.count
        let globals = files.filter { $0.file == .global }.count
        out.filesSplit = "\(NumberWording.count(globals)) global \u{00B7} \(NumberWording.count(files.count - globals)) project"
        if let codex = global?.codex, codex.present, !codex.notReadable, !codex.rules.folderNotReadable {
            let rules = codex.rules
            out.codexRules = rules.allow + rules.prompt + rules.forbidden + rules.other
        }
        out.codexSub = "Read-only summary"
        return out
    }

    /// "Read in 2 files · Edit in 1": the tools in the order their first wide allow is listed, each with the number of files
    /// that open it; "No rule opens a whole tool" when there is none.
    static func wideWhere(_ wide: [(tool: String, file: String)]) -> String {
        guard !wide.isEmpty else { return "No rule opens a whole tool" }
        var tools: [String] = []
        var filesOf: [String: Set<String>] = [:]
        for (tool, file) in wide {
            if filesOf[tool] == nil { tools.append(tool) }
            filesOf[tool, default: []].insert(file)
        }
        return tools.enumerated().map { index, tool in
            let count = filesOf[tool]?.count ?? 0
            return index == 0 ? "\(tool) in \(NumberWording.plural(count, "file"))" : "\(tool) in \(NumberWording.count(count))"
        }.joined(separator: " \u{00B7} ")
    }

    /// The project's name, as `RulesScopes` tells two folders of one name apart.
    static func projectName(_ file: FrameScope, projects: [RulesProject]) -> String {
        guard let dir = file.dir else { return "Global" }
        return projects.first { $0.dir == dir }?.name ?? (dir as NSString).lastPathComponent
    }

    /// The file as the page names it: `~/.claude/settings.json`, `payments-web/.claude/settings.local.json`.
    static func fileName(_ file: FrameScope, projects: [RulesProject]) -> String {
        guard file.dir != nil else { return "~/.claude/settings.json" }
        return "\(projectName(file, projects: projects))/.claude/settings\(file.scope == .local ? ".local" : "").json"
    }
}
