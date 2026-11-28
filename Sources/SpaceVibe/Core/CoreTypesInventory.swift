import Foundation

// inventory.read: what is installed. Field names are the core's JSON exactly (docs/internals/core-protocol.md,
// "Inventory and usage"; Go: core/internal/inventory). A member the wire always writes is `@CoreNullable`; one it omits
// when absent (`cells`, `override`, a counted cell's `errors`) is a plain optional.

/// A CLI's registry id on the wire. It is an open string (MC-R2 of docs/specs/2026-11-19-multi-cli.md): the core names
/// agents this build has no code for (the skills-only agents of pass one, MC-R17), and an item or a session of one must
/// decode. `claude` and `codex` are the two every v5 page knows; `allCases` and `other` are theirs alone, as before.
struct CoreCLI: RawRepresentable, Codable, CaseIterable, Hashable, Sendable {
    let rawValue: String

    init(rawValue: String) { self.rawValue = rawValue }

    static let claude = CoreCLI(rawValue: "claude")
    static let codex = CoreCLI(rawValue: "codex")

    /// The two CLIs the v5 pages read. An agent the core names beyond them is never in this list.
    static let allCases: [CoreCLI] = [.claude, .codex]

    /// The other of the two v5 CLIs. Only v5 code asks, and it only ever holds one of the two.
    var other: CoreCLI { self == .claude ? .codex : .claude }

    init(from decoder: Decoder) throws { rawValue = try decoder.singleValueContainer().decode(String.self) }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

enum CoreKind: String, Codable, Hashable, Sendable {
    case skill, agent, hook
}

enum CoreInventoryScope: String, Codable, Hashable, Sendable {
    case global, project
}

/// The usage cell of one CLI for one row. The wire object is keyed by `state`; `errors` is written for a hook only and
/// `last` is `null` when unknown.
enum CoreUsageCell: Equatable, Sendable {
    case counted(runs: Int, last: String?, errors: Int?)
    case pending(reason: String)
    case unmeasurable(reason: String)
    case missing
}

extension CoreUsageCell: Codable {
    private enum Keys: String, CodingKey { case state, runs, errors, last, reason }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        switch try c.decode(String.self, forKey: .state) {
        case "counted":
            self = .counted(runs: try c.decode(Int.self, forKey: .runs), last: try c.decodeIfPresent(String.self, forKey: .last), errors: try c.decodeIfPresent(Int.self, forKey: .errors))
        case "pending": self = .pending(reason: try c.decode(String.self, forKey: .reason))
        case "unmeasurable": self = .unmeasurable(reason: try c.decode(String.self, forKey: .reason))
        case "missing": self = .missing
        case let other: throw DecodingError.dataCorruptedError(forKey: .state, in: c, debugDescription: "unknown cell state \(other)")
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        switch self {
        case .counted(let runs, let last, let errors):
            try c.encode("counted", forKey: .state)
            try c.encode(runs, forKey: .runs)
            try c.encodeIfPresent(errors, forKey: .errors)
            if let last { try c.encode(last, forKey: .last) } else { try c.encodeNil(forKey: .last) }
        case .pending(let reason):
            try c.encode("pending", forKey: .state)
            try c.encode(reason, forKey: .reason)
        case .unmeasurable(let reason):
            try c.encode("unmeasurable", forKey: .state)
            try c.encode(reason, forKey: .reason)
        case .missing:
            try c.encode("missing", forKey: .state)
        }
    }
}

struct CoreCells: Codable, Equatable, Sendable {
    var claude: CoreUsageCell
    var codex: CoreUsageCell

    subscript(cli: CoreCLI) -> CoreUsageCell { cli == .claude ? claude : codex }
}

/// A skill or a subagent.
struct CoreInventoryItem: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var cli: CoreCLI
    /// `skill` or `agent`.
    var kind: CoreKind
    var name: String
    var entry: String
    var description: String
    /// `user`, `link`, or a plugin name.
    var owner: String
    var path: String
    var file: String
    var removable: Bool
    var scope: CoreInventoryScope
    @CoreNullable var project: String?
    var inOther: Bool
    /// The matrix row: `<kind>:<project or empty>:<bare name>`.
    var key: String
    /// Written on every Claude global skill (`null` when settings hold no value) and omitted on all other items, so
    /// presence is its own flag.
    var hasSkillOverride: Bool
    var skillOverride: String?
    /// Omitted until usage is attached.
    var cells: CoreCells?
    /// One cell per registry CLI; written by `loadout.rows` only, and the same on every member of a row key.
    var cliCells: CoreCLICells?
    /// `loadout.rows` only: the path of the readers-map folder the item was read from (`CoreLoadoutRows.folders`).
    var folder: String?
    /// `loadout.rows` only: the item's path with every link followed. Members with one `realPath` are one file (D53).
    var realPath: String?
    /// `loadout.rows` only (RB-E5): when SpaceVibe first saw this id, ISO text; omitted when unknown. The same time decides
    /// the D63 note, so the two agree.
    var firstSeen: String?

    private enum Keys: String, CodingKey {
        case id, cli, kind, name, entry, description, owner, path, file, removable, scope, project, inOther, skillOverride = "override", key, cells, cliCells
        case folder, realPath, firstSeen
    }

    init(id: String, cli: CoreCLI, kind: CoreKind, name: String, entry: String, description: String, owner: String, path: String, file: String, removable: Bool, scope: CoreInventoryScope, project: String?, inOther: Bool, key: String, hasSkillOverride: Bool = false, skillOverride: String? = nil, cells: CoreCells? = nil, cliCells: CoreCLICells? = nil, folder: String? = nil, realPath: String? = nil, firstSeen: String? = nil) {
        self.id = id; self.cli = cli; self.kind = kind; self.name = name; self.entry = entry; self.description = description
        self.owner = owner; self.path = path; self.file = file; self.removable = removable; self.scope = scope
        self.project = project; self.inOther = inOther; self.key = key; self.hasSkillOverride = hasSkillOverride; self.skillOverride = skillOverride; self.cells = cells
        self.cliCells = cliCells
        self.folder = folder
        self.realPath = realPath
        self.firstSeen = firstSeen
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        id = try c.decode(String.self, forKey: .id)
        cli = try c.decode(CoreCLI.self, forKey: .cli)
        kind = try c.decode(CoreKind.self, forKey: .kind)
        name = try c.decode(String.self, forKey: .name)
        entry = try c.decode(String.self, forKey: .entry)
        description = try c.decode(String.self, forKey: .description)
        owner = try c.decode(String.self, forKey: .owner)
        path = try c.decode(String.self, forKey: .path)
        file = try c.decode(String.self, forKey: .file)
        removable = try c.decode(Bool.self, forKey: .removable)
        scope = try c.decode(CoreInventoryScope.self, forKey: .scope)
        project = try c.decode(CoreNullable<String>.self, forKey: .project).wrappedValue
        inOther = try c.decode(Bool.self, forKey: .inOther)
        key = try c.decode(String.self, forKey: .key)
        hasSkillOverride = c.contains(.skillOverride)
        skillOverride = try c.decodeIfPresent(String.self, forKey: .skillOverride)
        cells = try c.decodeIfPresent(CoreCells.self, forKey: .cells)
        cliCells = try c.decodeIfPresent(CoreCLICells.self, forKey: .cliCells)
        folder = try c.decodeIfPresent(String.self, forKey: .folder)
        realPath = try c.decodeIfPresent(String.self, forKey: .realPath)
        firstSeen = try c.decodeIfPresent(String.self, forKey: .firstSeen)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(id, forKey: .id)
        try c.encode(cli, forKey: .cli)
        try c.encode(kind, forKey: .kind)
        try c.encode(name, forKey: .name)
        try c.encode(entry, forKey: .entry)
        try c.encode(description, forKey: .description)
        try c.encode(owner, forKey: .owner)
        try c.encode(path, forKey: .path)
        try c.encode(file, forKey: .file)
        try c.encode(removable, forKey: .removable)
        try c.encode(scope, forKey: .scope)
        try c.encode(CoreNullable(wrappedValue: project), forKey: .project)
        try c.encode(inOther, forKey: .inOther)
        if hasSkillOverride { try c.encode(CoreNullable(wrappedValue: skillOverride), forKey: .skillOverride) }
        try c.encode(key, forKey: .key)
        try c.encodeIfPresent(cells, forKey: .cells)
        try c.encodeIfPresent(cliCells, forKey: .cliCells)
        try c.encodeIfPresent(folder, forKey: .folder)
        try c.encodeIfPresent(realPath, forKey: .realPath)
        try c.encodeIfPresent(firstSeen, forKey: .firstSeen)
    }
}

/// What the logs say about one hook (Claude only).
struct CoreHookUsage: Codable, Equatable, Sendable {
    var runs: Int
    /// Over timed runs; Go writes an integer.
    @CoreNullable var avgMs: Int?
    var totalMs: Double
    var errors: Int
    @CoreNullable var last: String?
}

struct CoreInventoryHook: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var cli: CoreCLI
    /// Always `hook`.
    var kind: CoreKind
    var event: String
    @CoreNullable var matcher: String?
    var command: String
    @CoreNullable var timeout: Double?
    var async: Bool
    var owner: String
    var removable: Bool
    var dead: Bool
    var paths: [String]
    var hash: String
    var file: String
    var scope: CoreInventoryScope
    @CoreNullable var project: String?
    /// `hook:<project or empty>:<hash>`.
    var key: String
    var cells: CoreCells?
    /// As on `CoreInventoryItem`: one cell per registry CLI, `loadout.rows` only.
    var cliCells: CoreCLICells?
    /// `loadout.rows` only: the readers-map entry of the file that holds the hook (equals `file`).
    var folder: String?
    /// Always written; `null` when unknown or not logged.
    @CoreNullable var usage: CoreHookUsage?
    /// As on `CoreInventoryItem`: `loadout.rows` only, omitted when unknown.
    var firstSeen: String? = nil
}

/// The `inventory.read` result: no `cells`, hook `usage` null.
struct CoreInventorySnapshot: Codable, Equatable, Sendable {
    var items: [CoreInventoryItem]
    var hooks: [CoreInventoryHook]
    var problems: [String]
    /// Hook events per CLI (`claude`, `codex`).
    var events: [String: [String]]
    /// Config root per CLI (`claude`, `codex`).
    var roots: [String: String]
}
