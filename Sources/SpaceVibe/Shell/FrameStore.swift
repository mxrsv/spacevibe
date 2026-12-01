import Foundation
import Observation

/// One engine reading the store holds. A write names the ones it touched, and only those are read again (AR2).
enum FrameSource: Hashable, Sendable {
    case registry, inventory, loadout, limits, activity, journal
    /// `clis.state`: found, tracked and pinned per agent, kept in `snapshot.agents` (MC-R18).
    case agents
    case rules(FrameScope)
    /// `findings.kept`: the Keep list, kept in `facts.findings.kept`.
    case kept
    /// `clean.scan`: what Clean can move, kept in `snapshot.clean`. Never part of the refresh (`FrameStore.readClean`).
    case clean
}

/// Where one source stands. A failure keeps the last reading: `failed` with data is a refresh that failed, without data a
/// page that cannot show anything yet.
enum FrameSourceState: Equatable, Sendable {
    case loading, ready
    case failed(String)
}

/// The redesign's one app-wide data store (plan AR2). It holds the latest `clis.registry`, `clis.state`, `inventory.read`, `loadout.rows`,
/// `rules.snapshot` (global and both files of every known project), `limits.read`, the `activity.subscribe` reports,
/// `journal.history` and `findings.kept`, and it is the only object of the new frame that talks to `CoreService`. Pages
/// read `world(now:)`.
///
/// - Reads everything at `start()`, again on app activation (`refresh()`, skipped inside `refreshInterval`) and on ⌘R
///   (`refresh(force: true)`); a write re-reads only the sources it touched (`reread`). `clean.scan` joins `start()` and ⌘R
///   only (RD45).
/// - Owns the usage scan the core keeps (`usage.scan`): one at start and on each refresh, then `loadout.rows` again. A
///   core that restarted answers `scanning` with no scan running, which starts one.
/// - Activity comes from one live subscription; without one (it failed or ended), `activity.read` stands in and the next
///   refresh subscribes again.
/// - A later answer of the same source wins; an older one that arrives late is dropped.
///
/// It exists only while the redesign switch is on: the app's `FrameModel` holds it (`SpaceVibeFrameApp`), and the main,
/// Settings and Journal windows read the same one. The v5 pages keep their own reads.
@MainActor
@Observable
final class FrameStore {
    /// The same interval as the v5 `AgentsPage.refreshInterval`: activation and a return burst read once.
    static let refreshInterval: TimeInterval = 10

    /// The latest readings. A reading equal to the one held is not stored again (`update`), so it redraws nothing and keeps the
    /// cached world (`world(now:)`).
    private(set) var snapshot: FrameSnapshot {
        get { storedSnapshot }
        set {
            storedSnapshot = newValue
            worldInputs &+= 1
        }
    }
    private var storedSnapshot = FrameSnapshot()
    private(set) var states: [FrameSource: FrameSourceState] = [:]
    /// Sources with a read in flight, data or not: a page that re-reads on demand (Clean's Scan Again) shows it pending.
    private(set) var reading: Set<FrameSource> = []
    private(set) var isScanning = false
    /// The core's sentence when the last usage scan failed.
    private(set) var scanFailure: String?
    /// The derivations' other inputs (`FrameFacts`). The store fills `findings.kept` from each `findings.kept` and
    /// `findings.hookErrorsLastWeek` from each `loadout.rows`; the rest are set by their owners or still empty. Which agents
    /// the pages show and Balance compares is `snapshot.agents` (`clis.state`), never a preference of the shell's.
    var facts: FrameFacts {
        get { storedFacts }
        set {
            guard newValue != storedFacts else { return }
            storedFacts = newValue
            worldInputs &+= 1
        }
    }
    private var storedFacts = FrameFacts()

    /// Reads `clean.scan` (RB-R5 sets it). The scan walks every log of every CLI (the RB-E7 build-review), so it is never
    /// polled: the 10 s activation refresh skips it, and only `readClean()` runs it: once at `start()` (RD45), when Clean
    /// opens, on Scan Again, after a write that touched it, and on ⌘R (`refresh(force: true)`). `FrameModel` sets it to the
    /// core's `clean.scan`; nil (a test, a shot) reads nothing.
    @ObservationIgnored var cleanScanner: (@MainActor () async throws -> CoreCleanScan)?

    @ObservationIgnored private let core: any CoreService
    @ObservationIgnored private var generations: [FrameSource: Int] = [:]
    @ObservationIgnored private var lastRefresh: Date?
    @ObservationIgnored private var subscription: Task<Void, Never>?
    @ObservationIgnored private(set) var isStarted = false
    @ObservationIgnored private var hasKept = false
    /// The `clean.scan` in flight, which a second `readClean` joins.
    @ObservationIgnored private var cleanRead: Task<Bool, Never>?
    /// The one-time move of kept Hook findings to the per-CLI row ids ran (`migrateKeptHookIDs`).
    @ObservationIgnored private var hasMigratedKept = false
    /// The controls with a write running, shared by every `FrameWrites` over this store.
    @ObservationIgnored let writesPending = FrameWritesPending()

    init(core: any CoreService) {
        self.core = core
    }

    /// How long after the clock a world was built with it is handed out again for the same readings and facts: one render asks
    /// for the world from the sidebar, the page's parts and its rows, each with its own `Date()`, milliseconds apart. A clock
    /// earlier than the build's, or this much later, builds a new one.
    static let worldReuse: TimeInterval = 0.5
    /// Bumped by every change of `snapshot` or `facts`: a cached world built before it is never handed out.
    @ObservationIgnored private var worldInputs = 0
    @ObservationIgnored private var cachedWorlds: (inputs: Int, built: [(now: Date, world: FrameWorld, stamp: Int)]) = (0, [])
    /// How many worlds were built: each build's stamp (`stampedWorld`), and what the tests count.
    @ObservationIgnored private(set) var worldBuilds = 0

    /// The derivations of the readings and facts held now, at `now`. Built once per change of either and reused within
    /// `worldReuse` of the clock it was built with, so one render builds it once instead of once per caller.
    func world(now: Date = Date()) -> FrameWorld { stampedWorld(now: now).world }

    /// `world(now:)` with the build it came from: equal stamps are the same world, so a page can keep what it derived from it.
    func stampedWorld(now: Date = Date()) -> (world: FrameWorld, stamp: Int) {
        // Read through the observed properties, so a view that asks is redrawn when either changes, cached or not.
        let snapshot = snapshot, facts = facts
        if cachedWorlds.inputs != worldInputs { cachedWorlds = (worldInputs, []) }
        if let hit = cachedWorlds.built.first(where: { now >= $0.now && now.timeIntervalSince($0.now) < Self.worldReuse }) {
            return (hit.world, hit.stamp)
        }
        worldBuilds += 1
        let world = FrameWorld(snapshot: snapshot, facts: facts, now: now)
        cachedWorlds.built.append((now, world, worldBuilds))
        // A few clocks at once (a page that draws at a minute's start beside the sidebar's now), never an unbounded list.
        if cachedWorlds.built.count > 4 { cachedWorlds.built.removeFirst() }
        return (world, worldBuilds)
    }

    /// Stores a reading only when it differs from the one held: an equal one would redraw every page and rebuild the world for
    /// nothing (the activation refresh re-reads every source).
    private func update<Value: Equatable>(_ field: WritableKeyPath<FrameSnapshot, Value>, _ value: Value) {
        if storedSnapshot[keyPath: field] != value { snapshot[keyPath: field] = value }
    }

    private func setState(_ source: FrameSource, _ state: FrameSourceState?) {
        if states[source] != state { states[source] = state }
    }

    private func markReading(_ source: FrameSource, _ isReading: Bool) {
        guard reading.contains(source) != isReading else { return }
        if isReading { reading.insert(source) } else { reading.remove(source) }
    }

    /// A write service over this store's core and `toasts`: what a window beside the frame (the Journal window) writes
    /// through, so it takes the same path (AR4) without reaching the core itself.
    func makeWrites(toasts: ToastCenter) -> FrameWrites { FrameWrites(core: core, store: self, toasts: toasts) }

    /// Sources not answered yet, and sources that failed with nothing read before: the input of `FrameWorld.figure`.
    var loading: Set<FrameSource> { Set(states.filter { $0.value == .loading }.keys) }
    var failedEmpty: Set<FrameSource> {
        Set(states.filter { if case .failed = $0.value { return !hasData($0.key) } else { return false } }.keys)
    }

    var isSubscribed: Bool { subscription != nil }

    // MARK: Reading

    /// The first read of everything, the scan, the subscription and one `clean.scan` (RD45: the sidebar shows Clean's figure
    /// on every page from launch). Safe to call again.
    func start(now: Date = Date()) async {
        guard !isStarted else { return }
        isStarted = true
        lastRefresh = now
        subscribe()
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.readEverything(refreshProjects: true) }
            group.addTask { await self.readClean() }
        }
        await migrateKeptHookIDs()
    }

    /// Hook rows were keyed by the core key for one CLI's part (Claude Code's, else the first CLI's) and `<key>@<cli>` for the
    /// others; every part is now `<key>@<cli>`, so a part never takes another CLI's id when a member comes or goes. A Keep
    /// entry stored under the old id moves once to the new one (`findings.keep` the new, then `findings.unkeep` the old;
    /// both journaled), so kept Hook findings stay kept. Runs once per launch after the first reading of the Keep list and
    /// the rows; an id it cannot move stays as it was.
    func migrateKeptHookIDs() async {
        guard !hasMigratedKept, hasKept, let loadout = snapshot.loadout else { return }
        hasMigratedKept = true
        let moves = FrameRow.keptHookIDMoves(kept: facts.findings.kept, loadout: loadout)
        guard !moves.isEmpty else { return }
        for move in moves {
            do {
                _ = try await core.findingsKeep(id: move.new)
                _ = try await core.findingsUnkeep(id: move.old)
            } catch {
                break
            }
        }
        await reread([.kept, .journal])
    }

    /// Files may have changed outside the app. Skipped inside `refreshInterval` of the last refresh unless `force` (⌘R). Activity
    /// is read first, before that guard (GW23): the window coming forward is a moment the owner looks, so the subscription
    /// is asked for a report now even when the rest was read a moment ago.
    func refresh(force: Bool = false, now: Date = Date()) async {
        guard isStarted else { return }
        if subscription != nil { await core.activityRefresh() }
        if !force, let last = lastRefresh, now.timeIntervalSince(last) < Self.refreshInterval { return }
        lastRefresh = now
        if subscription == nil { subscribe() }
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.readEverything(refreshProjects: force) }
            if force { group.addTask { await self.readClean() } }
        }
    }

    /// `clean.scan` now, through `cleanScanner`: at launch, on opening Clean and on ⌘R, never on the activation refresh. A call
    /// while a scan runs joins it instead of starting a second one (the walk reads every log). A failure keeps the last scan
    /// (`failed` with data). True when the scan this call waited for answered; false without a scanner.
    @discardableResult
    func readClean() async -> Bool {
        if let cleanRead { return await cleanRead.value }
        guard cleanScanner != nil else { return false }
        let task = Task { @MainActor in await self.scanClean() }
        cleanRead = task
        return await task.value
    }

    /// A scan that starts after the one in flight, if any: what a write that touched Clean needs, since a scan that began
    /// before the write cannot see what it moved.
    func readCleanAfterWrite() async {
        if let cleanRead { _ = await cleanRead.value }
        await readClean()
    }

    private func scanClean() async -> Bool {
        defer { cleanRead = nil }
        guard let cleanScanner else { return false }
        let generation = begin(.clean)
        defer { if isLatest(.clean, generation) { markReading(.clean, false) } }
        do {
            let scan = try await cleanScanner()
            guard isLatest(.clean, generation) else { return false }
            update(\.clean, scan)
            setState(.clean, .ready)
            return true
        } catch is CancellationError {
            return false
        } catch {
            if isLatest(.clean, generation) { setState(.clean, .failed(AppEnvironment.message(error))) }
            return false
        }
    }

    /// Reads these sources again, at once. A write and its Undo call it with the sources they touched.
    func reread(_ sources: Set<FrameSource>) async {
        await withTaskGroup(of: Void.self) { group in
            for source in sources { group.addTask { await self.read(source, refreshProjects: false) } }
        }
    }

    /// Ends the subscription (the frame closed).
    func stop() {
        subscription?.cancel()
        subscription = nil
    }

    private func readEverything(refreshProjects: Bool) async {
        var sources: Set<FrameSource> = [.registry, .agents, .inventory, .loadout, .limits, .journal, .kept]
        if subscription == nil { sources.insert(.activity) }
        sources.formUnion(snapshot.rules.keys.filter { $0 != .global }.map(FrameSource.rules))
        await withTaskGroup(of: Void.self) { group in
            for source in sources { group.addTask { await self.read(source, refreshProjects: refreshProjects) } }
            group.addTask { await self.read(.rules(.global), refreshProjects: refreshProjects) }
            group.addTask { await self.scan() }
        }
    }

    private func hasData(_ source: FrameSource) -> Bool {
        switch source {
        case .registry: !snapshot.registry.isEmpty
        case .agents: snapshot.agents != nil
        case .inventory: snapshot.inventory != nil
        case .loadout: snapshot.loadout != nil
        case .limits: snapshot.limits != nil
        case .activity: snapshot.activity != nil
        case .journal: snapshot.journal != nil
        case .rules(let file): snapshot.rules[file] != nil
        case .kept: hasKept
        case .clean: snapshot.clean != nil
        }
    }

    private func begin(_ source: FrameSource) -> Int {
        let next = (generations[source] ?? 0) + 1
        generations[source] = next
        if !hasData(source) { setState(source, .loading) }
        markReading(source, true)
        return next
    }

    private func isLatest(_ source: FrameSource, _ generation: Int) -> Bool { generations[source] == generation }

    /// `mayRestartScan` is false for the read that follows a scan, so a core that keeps answering `scanning` is not asked
    /// again and again; the next refresh scans.
    private func read(_ source: FrameSource, refreshProjects: Bool, mayRestartScan: Bool = true) async {
        let generation = begin(source)
        defer { if isLatest(source, generation) { markReading(source, false) } }
        do {
            switch source {
            case .registry:
                let value = try await core.clisRegistry().clis
                if isLatest(source, generation) { update(\.registry, value) }
            case .agents:
                // A list the core cannot read is refused, never read as empty: the last one read stays.
                let value = try await core.clisState()
                if isLatest(source, generation) { update(\.agents, value) }
            case .inventory:
                let value = try await core.inventoryRead()
                if isLatest(source, generation) { update(\.inventory, value) }
            case .loadout:
                let value = try await core.loadoutRows()
                guard isLatest(source, generation) else { return }
                update(\.loadout, value)
                facts.findings.hookErrorsLastWeek = FindingFacts.hookErrorsLastWeek(in: value)
                // A restarted core has no scan result: it answers `scanning` until someone scans.
                if mayRestartScan, value.usage == .scanning, !isScanning, scanFailure == nil {
                    setState(source, .ready)
                    await scan()
                    return
                }
            case .limits:
                let value = try await core.limitsRead()
                if isLatest(source, generation) { update(\.limits, value) }
            case .activity:
                // The subscription keeps Activity current; a read would race its pushes. A write that touched Activity (Stop)
                // asks it for a report now instead of waiting for the next slow poll.
                guard subscription == nil else {
                    await core.activityRefresh()
                    return
                }
                let value = try await core.activityRead()
                if isLatest(source, generation) { update(\.activity, value) }
            case .journal:
                let value = try await core.journalHistory()
                if isLatest(source, generation) { update(\.journal, value) }
            case .kept:
                // A list the core cannot read is refused, never read as empty: the last one read stays.
                let value = try await core.findingsKept()
                if isLatest(source, generation) {
                    facts.findings.kept = Set(value.kept)
                    hasKept = true
                }
            case .clean:
                // Only `readClean` reads it (never polled); a write that touched Clean asks for a scan that starts after it.
                await readCleanAfterWrite()
                return
            case .rules(let file):
                let value = try await core.rulesSnapshot(scope: file.scope, dir: file.dir, refreshProjects: refreshProjects && file == .global)
                guard isLatest(source, generation) else { return }
                update(\.rules[file], value)
                if file == .global { await followProjects(value.projectDirs) }
            }
            if isLatest(source, generation) { setState(source, .ready) }
        } catch is CancellationError {
            return
        } catch {
            if isLatest(source, generation) { setState(source, .failed(AppEnvironment.message(error))) }
        }
    }

    /// The global reading lists the known projects: their two files are read, and a project no longer listed is dropped.
    private func followProjects(_ dirs: [String]) async {
        let wanted = Set(dirs.flatMap { [FrameScope.shared($0), FrameScope.local($0)] })
        // A read of a dropped file may still be in flight (the refresh asks for every known file beside the global one): its
        // generation moves on, so its late answer is dropped instead of bringing the file back.
        let dropped = Set(snapshot.rules.keys).union(states.keys.compactMap { if case .rules(let file) = $0 { file } else { nil } })
            .filter { $0 != .global && !wanted.contains($0) }
        for file in dropped {
            snapshot.rules[file] = nil
            states[.rules(file)] = nil
            generations[.rules(file), default: 0] += 1
            markReading(.rules(file), false)
        }
        let fresh = wanted.filter { snapshot.rules[$0] == nil && states[.rules($0)] != .loading }
        await withTaskGroup(of: Void.self) { group in
            for file in fresh { group.addTask { await self.read(.rules(file), refreshProjects: false) } }
        }
    }

    /// One `usage.scan` at a time, then `loadout.rows` again: the core attaches the finished scan to the rows it sends next.
    private func scan() async {
        guard !isScanning else { return }
        if !isScanning { isScanning = true }
        do {
            let result = try await core.usageScan(progress: nil)
            // The scan's problems (an unreadable usage archive: the logs Clean moved are not counted) are shown, not dropped.
            update(\.usageProblems, result.problems ?? [])
            update(\.usageWindows, result.windows)
            if scanFailure != nil { scanFailure = nil }
        } catch is CancellationError {
            // The next refresh scans again.
        } catch {
            let failure = AppEnvironment.message(error)
            if scanFailure != failure { scanFailure = failure }
        }
        if isScanning { isScanning = false }
        await read(.loadout, refreshProjects: false, mayRestartScan: false)
    }

    private func subscribe() {
        if snapshot.activity == nil { setState(.activity, .loading) }
        let stream = core.activitySubscribe()
        subscription = Task { [weak self] in
            do {
                for try await report in stream {
                    guard let self else { return }
                    self.update(\.activity, report)
                    self.setState(.activity, .ready)
                }
            } catch is CancellationError {
                return
            } catch {
                self?.setState(.activity, .failed(AppEnvironment.message(error)))
            }
            self?.subscription = nil
        }
    }
}
