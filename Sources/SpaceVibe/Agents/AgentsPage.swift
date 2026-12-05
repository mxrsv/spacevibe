import Foundation

/// What the Agents page reads (PT-R5: never a guess): the registry and its read state, Settings › CLIs (`CLIPreferences`:
/// Show and the Balance pins), the readers map of `loadout.rows` and its read state, and the Tracked figure the sidebar shows
/// (`FrameWorld.figure(for: .agents)`, AR3).
struct AgentsInputs {
    var registry: [CoreRegistryCLI]
    var registryState: FrameSourceState?
    /// `loadout.rows`' readers map; nil before it was read.
    var folders: [CoreReadersFolder]?
    var foldersState: FrameSourceState?
    var trackedFigure: PageFigure

    @MainActor
    static func live(_ store: FrameStore, now: Date = Date()) -> AgentsInputs {
        AgentsInputs(registry: store.snapshot.registry, registryState: store.states[.registry], folders: store.snapshot.loadout?.folders,
                     foldersState: store.states[.loadout],
                     trackedFigure: store.world(now: now).figure(for: .agents, loading: store.loading, failed: store.failedEmpty))
    }
}

/// The Agents page's filter pills (`pill('All · 10')`, `On this Mac`, `Tracked`, `Pinned`, `Not found`).
enum AgentsFilter: String, CaseIterable, Identifiable, Sendable {
    case all, onMac, tracked, pinned, notFound

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "All"
        case .onMac: "On this Mac"
        case .tracked: "Tracked"
        case .pinned: "Pinned"
        case .notFound: "Not found"
        }
    }
}

/// One row of the Agents table: an agent the registry lists, with what Settings › CLIs says about it.
struct AgentsRow: Identifiable, Equatable, Sendable {
    let cli: CLIIdentity
    /// The agent's own Skills folder from the readers map (its Subagents folder when it has no Skills one), with `~`; nil when
    /// the map lists none for it.
    let folder: String?
    let found: FoundMark.State
    /// Settings › CLIs › Show: SpaceVibe lists its rows and sessions.
    let isTracked: Bool
    /// False for the last tracked agent: one stays shown ("Show guard").
    let canChangeTrack: Bool
    /// Its place among the Balance pins (1 based, registry order); nil when not pinned.
    let pinNumber: Int?
    /// It holds Skills or Subagents, so Balance can compare it.
    let canBalance: Bool
    /// Pin can be pressed now: it can be compared, and fewer than three are pinned.
    let canPin: Bool

    var id: String { cli.id }
    var isPinned: Bool { pinNumber != nil }
    var isFound: Bool { found == .found }

    /// Why Pin is greyed out, as its tooltip.
    var pinHelp: String {
        canPin ? "Compare \(cli.name) in Balance" : "Three agents are pinned; unpin one to pin \(cli.name)"
    }

    func matches(_ filter: AgentsFilter) -> Bool {
        switch filter {
        case .all: true
        case .onMac: found == .found
        case .tracked: isTracked
        case .pinned: isPinned
        case .notFound: found == .notFound
        }
    }
}

/// The Agents page (PT-R4, mock D33, `agents-config`): which agents the registry lists, whether each is on this Mac, which
/// ones SpaceVibe tracks (Show) and which ones Balance compares (the pins, RD55). Pure: built from `AgentsInputs` and
/// `CLIPreferences`, read by the hero row, the table and the panel alike.
struct AgentsPage: Equatable, Sendable {
    enum Phase: Equatable, Sendable {
        /// The registry has not answered yet.
        case reading
        /// The registry could not be read and nothing was read before.
        case failed(String)
        case ready
    }

    let phase: Phase
    /// Every agent, registry order.
    let rows: [AgentsRow]
    /// The pinned agents in their order.
    let pins: [AgentsRow]
    /// The agents whose folders are on this Mac; nil while the readers map is not known.
    let foundCount: Int?
    /// The readers map is being read (its first answer), as opposed to failed.
    let isReadingFolders: Bool
    /// The Tracked figure, the same value the sidebar shows (AR3).
    let trackedFigure: PageFigure

    @MainActor
    init(_ inputs: AgentsInputs, preferences: CLIPreferences) {
        let registry = inputs.registry
        let installed = CLIPreferences.installedForBalance(inputs.folders)
        if registry.isEmpty, case .failed(let sentence) = inputs.registryState {
            phase = .failed(sentence)
        } else if registry.isEmpty {
            phase = .reading
        } else {
            phase = .ready
        }
        isReadingFolders = installed == nil && inputs.foldersState != nil && {
            if case .failed = inputs.foldersState { return false }
            return true
        }()
        let found: (String) -> FoundMark.State = { id in
            guard let installed else { return Self.unknownFound(reading: inputs.foldersState) }
            return installed.contains(id) ? .found : .notFound
        }
        let pinned = preferences.pins(in: registry, installed: installed)
        let settings = SettingsCLIRow.rows(registry: registry, preferences: preferences, installed: installed)
        let rows = zip(registry, settings).map { cli, setting in
            AgentsRow(cli: setting.cli, folder: Self.folder(of: cli.id, in: inputs.folders), found: found(cli.id),
                      isTracked: setting.isShown, canChangeTrack: setting.canChangeShow,
                      pinNumber: pinned.firstIndex(of: cli.id).map { $0 + 1 }, canBalance: CLIPreferences.canBalance(cli),
                      canPin: setting.canChangePin)
        }
        self.rows = rows
        pins = pinned.compactMap { id in rows.first { $0.id == id } }
        foundCount = installed.map { set in rows.filter { set.contains($0.id) }.count }
        trackedFigure = inputs.trackedFigure
    }

    /// A readers map not known yet reads as pending while `loadout.rows` is first read, and as "Not known" once it failed.
    private static func unknownFound(reading state: FrameSourceState?) -> FoundMark.State {
        if case .failed = state { return .unknown }
        return .reading
    }

    /// The agent's own Skills folder (else its Subagents folder) from the readers map: the folder SpaceVibe copies into
    /// (`copyTarget`), owned by that agent.
    static func folder(of id: String, in folders: [CoreReadersFolder]?) -> String? {
        let own = (folders ?? []).filter { $0.ownedBy == id && $0.copyTarget }
        let folder = own.first { $0.kind == .skill } ?? own.first { $0.kind == .agent }
        return folder.map { ($0.path as NSString).abbreviatingWithTildeInPath }
    }

    // MARK: Figures

    var total: Int { rows.count }
    var notFoundCount: Int? { foundCount.map { total - $0 } }

    /// The hero: the agents found, "of N".
    var heroValue: String? { foundCount.map(NumberWording.count) ?? (isReadingFolders ? nil : Self.unknownFigure) }
    var heroUnit: String { "of \(NumberWording.count(total))" }
    static let heroSub = "Has its folders on this Mac"

    /// The Tracked tile reads the sidebar's figure: pending while the registry reads.
    var trackedValue: String? {
        if case .count(let n, _) = trackedFigure { return NumberWording.count(n) }
        return trackedFigure == .pending ? nil : Self.unknownFigure
    }

    var trackedCount: Int { rows.filter(\.isTracked).count }

    var notFoundValue: String? { notFoundCount.map(NumberWording.count) ?? (isReadingFolders ? nil : Self.unknownFigure) }

    /// A figure the page cannot know (the readers map failed): a dash, never a 0 that looks final.
    static let unknownFigure = "\u{2013}"

    /// "agent" or "agents" after a figure.
    static func agentsUnit(_ value: String?) -> String { value == "1" ? "agent" : "agents" }

    // MARK: Filters and search

    /// The pill's count; nil when it is not known (the readers map), so the pill shows its name alone.
    func count(_ filter: AgentsFilter) -> Int? {
        switch filter {
        case .onMac, .notFound: foundCount == nil ? nil : rows.filter { $0.matches(filter) }.count
        default: rows.filter { $0.matches(filter) }.count
        }
    }

    /// The rows a filter and the search leave, registry order. The search matches the name and the folder.
    func shown(_ filter: AgentsFilter, query: FrameSearchQuery) -> [AgentsRow] {
        query.filter(rows.filter { $0.matches(filter) }) { [$0.cli.name, $0.folder] }
    }

    // MARK: Panel

    /// "2 of 3": the pins, at most three (RD55).
    var pinsCount: String { "\(NumberWording.count(pins.count)) of \(NumberWording.count(CLIPreferences.maxPins))" }

    static let pinsTitle = "Pinned order"
    static let pinsNote = "Balance compares these agents on Skills and Subagents, in this order. Two or three can be pinned, "
        + "only agents that hold Skills or Subagents; unpinning one of two turns Balance off."
    static let noPins = "Balance is off. Pin two or three agents to compare them."
}
