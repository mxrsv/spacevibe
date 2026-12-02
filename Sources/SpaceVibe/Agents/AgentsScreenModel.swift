import Foundation

/// The words of the redesign's Agents page (MC-R4, ND20, ND32; the mock's `agents-config`). "Agent" names Claude Code, Codex and
/// the like (ND29); "found" and "tracked" stand for "installed" and "enabled" (ND32).
enum AgentsPageWording {
    static let subtitle = "Which coding agents SpaceVibe watches, and which five lead every page"
    static let help = "Every agent SpaceVibe supports. Found means it is on this Mac; a tracked agent is watched; pinned agents, "
        + "at most five, are the ones every page shows and counts, in this order. The agent menus also reach a tracked agent that is not pinned."
    static let searchItems = "agents"

    static let agentColumn = "Agent"
    static let folderColumn = "Skills folder"
    static let presenceColumn = "On this Mac"
    static let trackColumn = "Track"
    static let pinColumn = "Pinned"

    static let found = "Found"
    static let notFound = "Not found"
    static let trackToPin = "Track to pin"
    static let pin = "Pin"

    static let pinnedOrder = "Pinned order"
    static let onThisMac = "On this Mac"
    static let reorderNote = "Drag to reorder. Pages show and count these agents, in this order. Pinning a sixth asks which one it replaces."
    static let nonePinned = "No agent is pinned, so the other pages show none. Pin one in the list."
    static let loading = "Reading which agents are on this Mac…"
    static let failedTitle = "Agents could not be read"
    static let staleTitle = "Agents could not be read again: this is the last list read"

    static func pinnedBadge(_ position: Int) -> String { "Pinned \(position)" }
    static func pinnedCount(_ count: Int, of max: Int) -> String { "\(count) of \(max)" }
    static func found(_ count: Int, of total: Int) -> (String, String) { (NumberWording.count(count), "of \(total)") }

    static func trackHelp(_ name: String, isTracked: Bool) -> String { isTracked ? "Stop tracking \(name)" : "Track \(name)" }
    static func pinHelp(_ name: String, isSuggested: Bool) -> String {
        isSuggested ? "Pin \(name): fewer than five agents are pinned" : "Pin \(name) in place of a pinned agent"
    }
    static func unpinHelp(_ name: String) -> String { "Unpin \(name)" }
    static func notFoundHelp(_ name: String) -> String { "\(name) is not on this Mac, so it cannot be tracked." }

    // The two questions ND20 asks before a write.

    static func replaceTitle(_ name: String, max: Int) -> String { "\(spelled(max)) agents are pinned. Which one does \(name) replace?" }

    /// "Five" for the limit the app ships with; a figure past nine.
    static func spelled(_ n: Int) -> String {
        let words = ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"]
        return words.indices.contains(n) ? words[n] : NumberWording.count(n)
    }
    static let replaceNote = "It takes that agent's place in the order. Undo puts it back."
    static func replaceButton(_ name: String) -> String { "Replace \(name)" }

    static func untrackTitle(_ name: String) -> String { "Stop tracking \(name)?" }
    static func untrackNote(_ name: String, position: Int) -> String {
        "\(name) is the \(ordinal(position)) pinned agent and leaves the pinned order. Every page stops showing it, its agent menus "
            + "too. Undo brings it back."
    }

    /// "second" for 2; "6th" past the ninth.
    static func ordinal(_ n: Int) -> String {
        let words = ["", "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth"]
        return (1..<words.count).contains(n) ? words[n] : "\(n)th"
    }
    static let untrackButton = "Stop Tracking"

    // Toasts after the core accepted a write.

    static func tracked(_ name: String) -> String { "Tracking \(name)." }
    static func untracked(_ name: String, wasPinned: Bool) -> String {
        wasPinned ? "Stopped tracking \(name). It is no longer pinned." : "Stopped tracking \(name)."
    }
    static func pinned(_ name: String, replacing: String?) -> String {
        replacing.map { "Pinned \(name) in place of \($0)." } ?? "Pinned \(name)."
    }
    static func unpinned(_ name: String) -> String { "Unpinned \(name). Pages no longer show it." }
    static let reordered = "Reordered the pinned agents."
}

/// The Agents page (MC-R4, MC-R18; the mock's `agents-config`): every registry agent with its mark, its own skills folder, whether
/// it is on this Mac, its Track switch and its pin, the five pills above the table, and the pinned order with the counts in the
/// right panel. Pure: built from the registry and `clis.state`, checked by the tests, drawn by `AgentsScreen`.
struct AgentsScreenModel: Sendable {
    enum Phase: Equatable, Sendable {
        /// `clis.state` has not answered yet.
        case loading
        /// It could not be read and nothing was read before.
        case failed(String)
        case normal
    }

    /// The pills (the mock's `All · 10`, `On this Mac · 7`, `Tracked · 6`, `Pinned · 5`, `Not found · 3`).
    enum Filter: String, CaseIterable, Sendable {
        case all, found, tracked, pinned, notFound

        var title: String {
            switch self {
            case .all: "All"
            case .found: "On this Mac"
            case .tracked: "Tracked"
            case .pinned: "Pinned"
            case .notFound: "Not found"
            }
        }
    }

    /// What the Pinned column holds.
    enum PinCell: Equatable, Sendable {
        /// Pinned at this place, 1 first.
        case pinned(Int)
        /// Tracked and not pinned: the Pin button, filled while fewer than five are pinned (the app suggests it, ND32).
        case pin(isSuggested: Bool)
        /// Found and not tracked: "Track to pin".
        case trackToPin
        /// Not found: nothing.
        case none
    }

    struct Row: Identifiable, Equatable, Sendable {
        let cli: CoreRegistryCLI
        let isFound: Bool
        let isTracked: Bool
        /// 1 first; nil when not pinned.
        let position: Int?
        /// The agent's own skills folder with the home as `~`; nil when the agent is not found (the mock leaves it empty).
        let folder: String?
        let pin: PinCell

        var id: String { cli.id }
        var identity: CLIIdentity { CLIIdentity(id: cli.id, name: cli.name) }
        var name: String { cli.name }
        var isPinned: Bool { position != nil }

        /// What VoiceOver reads for the row: "Codex, found, tracked, pinned 2".
        var spoken: String {
            var parts = [name, isFound ? "found" : "not found"]
            if isFound { parts.append(isTracked ? "tracked" : "not tracked") }
            if let position { parts.append("pinned \(position)") }
            return parts.joined(separator: ", ")
        }

        func matches(_ filter: Filter) -> Bool {
            switch filter {
            case .all: true
            case .found: isFound
            case .tracked: isTracked
            case .pinned: isPinned
            case .notFound: !isFound
            }
        }
    }

    let phase: Phase
    /// A refresh of `clis.state` failed after one was read: the core's sentence, shown above the last list read.
    var staleFailure: String?
    /// Every registry agent, in registry order.
    let rows: [Row]
    /// The pinned agents in their order.
    let pinned: [Row]
    let maxPinned: Int

    var foundCount: Int { rows.filter(\.isFound).count }
    var trackedCount: Int { rows.filter(\.isTracked).count }
    var notFoundCount: Int { rows.count - foundCount }
    var isFull: Bool { pinned.count >= maxPinned }

    func count(_ filter: Filter) -> Int { rows.filter { $0.matches(filter) }.count }

    /// The rows a pill and the search leave, in registry order.
    func rows(_ filter: Filter, query: FrameSearchQuery = FrameSearchQuery("")) -> [Row] {
        query.filter(rows.filter { $0.matches(filter) }) { [$0.name, $0.id, $0.folder] }
    }

    func row(_ id: String) -> Row? { rows.first { $0.id == id } }

    /// `home`: the folder `~` stands for in the paths (`NSHomeDirectory()` in the app).
    static func make(registry: [CoreRegistryCLI], state: CoreAgentsState?, sourceState: FrameSourceState?, home: String) -> AgentsScreenModel {
        guard let state else {
            if case .failed(let message) = sourceState {
                return AgentsScreenModel(phase: .failed(message), rows: [], pinned: [], maxPinned: CoreAgentsState.maxPinned)
            }
            return AgentsScreenModel(phase: .loading, rows: [], pinned: [], maxPinned: CoreAgentsState.maxPinned)
        }
        let isFull = state.pinned.count >= state.maxPinned
        let rows = registry.map { cli -> Row in
            let agent = state.agents.first { $0.id == cli.id }
            let found = agent?.found ?? false
            let tracked = found && (agent?.tracked ?? false)
            let position = state.pinned.firstIndex(of: cli.id).map { $0 + 1 }
            let pin: PinCell = if let position { .pinned(position) }
                else if tracked { .pin(isSuggested: !isFull) }
                else if found { .trackToPin }
                else { .none }
            return Row(cli: cli, isFound: found, isTracked: tracked, position: position,
                       folder: found ? agent.map { tilde($0.skills, home: home) } : nil, pin: pin)
        }
        let pinned = state.pinned.compactMap { id in rows.first { $0.id == id } }
        var stale: String?
        if case .failed(let message) = sourceState { stale = message }
        return AgentsScreenModel(phase: .normal, staleFailure: stale, rows: rows, pinned: pinned, maxPinned: state.maxPinned)
    }

    static func tilde(_ path: String, home: String) -> String {
        let home = home.hasSuffix("/") ? String(home.dropLast()) : home
        guard !home.isEmpty, path == home || path.hasPrefix(home + "/") else { return path }
        return "~" + path.dropFirst(home.count)
    }

    // MARK: What a press does (ND20)

    /// A press on Pin: pin at once while there is room, else ask which pinned agent it replaces (never push one out).
    enum PinPress: Equatable, Sendable {
        case pin
        case chooseReplacement
        /// Not tracked, or pinned already: the button is not offered.
        case none
    }

    func pinPress(_ id: String) -> PinPress {
        guard let row = row(id), row.isTracked, !row.isPinned else { return .none }
        return isFull ? .chooseReplacement : .pin
    }

    /// A press on the Track switch: tracking on at once, off at once, or off after asking once when the agent is pinned.
    enum TrackPress: Equatable, Sendable {
        case track, untrack
        case confirmUntrack(position: Int)
        /// Not found: there is no switch.
        case none
    }

    func trackPress(_ id: String) -> TrackPress {
        guard let row = row(id), row.isFound else { return .none }
        guard row.isTracked else { return .track }
        return row.position.map { .confirmUntrack(position: $0) } ?? .untrack
    }

    /// The pinned order after `id` is dropped onto the place of `target` (a drag in the pinned order), or after it moves one
    /// place by `offset` (VoiceOver's Move up and Move down). Nil when nothing would change.
    func order(moving id: String, onto target: String) -> [String]? {
        guard let to = pinned.firstIndex(where: { $0.id == target }) else { return nil }
        return order(moving: id, to: to)
    }

    func order(moving id: String, by offset: Int) -> [String]? {
        guard let from = pinned.firstIndex(where: { $0.id == id }) else { return nil }
        return order(moving: id, to: from + offset)
    }

    private func order(moving id: String, to index: Int) -> [String]? {
        var ids = pinned.map(\.id)
        guard let from = ids.firstIndex(of: id), index >= 0, index < ids.count, index != from else { return nil }
        ids.remove(at: from)
        ids.insert(id, at: index)
        return ids
    }
}
