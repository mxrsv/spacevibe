import Foundation

/// The seam between the screens and the engine (plan S.1; docs/internals/core-protocol.md). One method per RPC method,
/// taking and returning the DTOs of `CoreTypes*.swift`. `CoreClient` backs it with the Go core over stdio; a test
/// backs it with a fake.
///
/// Errors: a refusal from the engine is a `CoreError` (`status`, safe `message`). A cancelled call throws
/// `CancellationError`, which the wire reports as -32800. Every method fails with a `CoreError` of status 500 and the
/// startup sentence when the config folders could not be resolved.
protocol CoreService: Sendable {
    /// `initialize`: the core's name, version, env prefix and data folder (SV12).
    func initialize() async throws -> CoreInitializeResult
    /// `clis.registry`: every CLI the engine knows, in the fixed order, with its `supports` map. Reads nothing on disk.
    func clisRegistry() async throws -> CoreRegistryResult
    /// `clis.state` (MC-R18): every registry agent found, tracked and pinned, and the pinned ones in their order. Refused (409)
    /// when SpaceVibe's list of agents cannot be read.
    func clisState() async throws -> CoreAgentsState
    /// `clis.track`: tracking on or off; off unpins a pinned agent in the same write. One Journal entry.
    func clisTrack(cli: String, tracked: Bool) async throws -> CoreEntryResult
    /// `clis.pin`: a pin goes last, or takes the place of `replaces`; past five pinned a pin without `replaces` is refused.
    func clisPin(cli: String, pinned: Bool, replaces: String?) async throws -> CoreEntryResult
    /// `clis.reorder`: the same pinned agents in a new order.
    func clisReorder(pinned: [String]) async throws -> CoreEntryResult

    func inventoryRead() async throws -> CoreInventorySnapshot
    /// `progress` is called after every 20 files and once at the end, from a background executor. A second scan while one
    /// runs is a 409. The result is kept as the usage state `loadoutRows` attaches.
    func usageScan(progress: (@Sendable (CoreUsageProgress) -> Void)?) async throws -> CoreUsageResult
    func loadoutRows() async throws -> CoreLoadoutRows

    func activityRead() async throws -> CoreActivityReport
    /// `activity.subscribe` and `activity.unsubscribe` as one stream: the first element is the full snapshot, later ones
    /// are full reports pushed when the report changed (a slow poll, `CoreConnection.activityPollMs`), and ending or cancelling the iteration
    /// unsubscribes. A failed subscription ends the stream with the error.
    func activitySubscribe() -> AsyncThrowingStream<CoreActivityReport, Error>
    /// Asks the running subscription for a report now, for a moment someone looks (the window comes forward, the pointer
    /// reaches the widget): the report reaches every subscriber's stream. No subscriber, no read.
    func activityRefresh() async
    /// Asks one running session to end. Not undoable: the screen confirms first. The pid is never a parameter.
    func activityStop(cli: CoreCLI, id: String) async throws -> CoreStopResult

    func loadoutCopyToOther(id: String) async throws -> CoreEntryResult
    func loadoutRemoveItem(id: String) async throws -> CoreEntryResult
    func loadoutRemoveDeadHooks(cli: CoreCLI) async throws -> CoreEntryResult

    // The new frame's writes (RB-E3, RB-E4), beside the v5 ones until RB-X1 (plan AR1). Ids are `loadout.rows` member ids
    // (`items` and `extraItems`); CLIs and targets are registry ids.

    /// Copies a Skill or Subagent into each target's own folder; `alsoReaders` read a folder the copy went into.
    func loadoutCopyTo(id: String, targets: [String]) async throws -> CoreCopyToResult
    /// Removes every file each named CLI reads the item from; refused (409) when a CLI not named reads one of them.
    func loadoutRemoveFrom(id: String, clis: [String]) async throws -> CoreRemoveFromResult
    /// Removes exactly these members (items and Hooks, mixed) as one Journal entry, all or nothing.
    func loadoutRemoveMany(ids: [String]) async throws -> CoreRemoveManyResult
    /// The same, naming who beyond the agents the person was told loses a skill (`CoreReadersFolder.alsoReadBy`): the core
    /// refuses (409) a skill in a folder one of them reads unless they are named here.
    func loadoutRemoveMany(ids: [String], alsoReadBy: [String]) async throws -> CoreRemoveManyResult

    func journalUndo(id: String) async throws -> CoreUndoResult
    func journalHistory() async throws -> CoreJournalHistory

    /// `dir` is nil for the global scope and an absolute project folder otherwise.
    func rulesSnapshot(scope: CoreRuleScope, dir: String?, refreshProjects: Bool) async throws -> CoreRulesSnapshot
    func rulesPreview(scope: CoreRuleScope, dir: String?, capability: CoreCapability, verdict: CoreVerdict) async throws -> CoreCapabilityPreview
    func rulesSetCapability(scope: CoreRuleScope, dir: String?, capability: CoreCapability, verdict: CoreVerdict) async throws -> CoreSetCapabilityResult
    func rulesAdd(scope: CoreRuleScope, dir: String?, verdict: CoreVerdict, rule: String) async throws -> CoreEntryResult
    func rulesRemove(scope: CoreRuleScope, dir: String?, verdict: CoreVerdict, rule: String) async throws -> CoreEntryResult
    func rulesChangeVerdict(scope: CoreRuleScope, dir: String?, rule: String, from: CoreVerdict, to: CoreVerdict) async throws -> CoreEntryResult
    func rulesChangeVerdicts(scope: CoreRuleScope, dir: String?, to: CoreVerdict, rules: [CoreRuleMove]) async throws -> CoreEntryResult
    func rulesCheck(rule: String) async throws -> CoreRuleCheck
    /// Removes these rules (ids `<scope>:<verdict>:<rule>` of this scope) in one edit of the scope's file.
    func rulesRemoveMany(scope: CoreRuleScope, dir: String?, ids: [String]) async throws -> CoreEntryResult

    func limitsRead() async throws -> CoreLimitsResult

    /// The Keep list (RB-E5): finding ids the shell built, oldest first. Refused (409) when the file is not the list.
    func findingsKept() async throws -> CoreKeptFindings
    func findingsKeep(id: String) async throws -> CoreEntryResult
    func findingsUnkeep(id: String) async throws -> CoreEntryResult

    /// `clean.scan` (RB-E7): logs by CLI and age, the allowlisted caches, item sizes and the locks. Walks every log and cache
    /// tree, so it is read on demand (the Clean page opening, Scan Again, after a write), never on a timer.
    func cleanScan() async throws -> CoreCleanScan
    /// `clean.move`: these log buckets and caches to the macOS Trash as one Journal entry. `progress` gets `clean/progress`
    /// from a background executor. Cancelling the calling task stops the move before its next file: the answer is then the
    /// real result with `cancelled`, or `CancellationError` when nothing had moved yet.
    func cleanMove(logs: [CoreCleanLogPick], caches: [String], progress: (@Sendable (CoreCleanProgress) -> Void)?) async throws -> CoreCleanMoveResult
}

/// A fake that serves no Clean (the shot cores of other pages) refuses, so a stray call fails loudly instead of answering
/// with made-up sizes.
extension CoreService {
    func cleanScan() async throws -> CoreCleanScan { throw CoreError("clean.scan is not served here", status: 500) }
    func cleanMove(logs: [CoreCleanLogPick], caches: [String], progress: (@Sendable (CoreCleanProgress) -> Void)?) async throws -> CoreCleanMoveResult {
        throw CoreError("clean.move is not served here", status: 500)
    }
}

extension CoreService {
    /// A core that keeps no folder anyone else reads (a shot core, a fake) takes the removal as named.
    func loadoutRemoveMany(ids: [String], alsoReadBy: [String]) async throws -> CoreRemoveManyResult {
        try await loadoutRemoveMany(ids: ids)
    }
}

extension CoreService {
    /// A core with no subscription to refresh (a shot core, a fake).
    func activityRefresh() async {}
}
