import SwiftUI

/// The Clean shots (`SPACEVIBE_SHOT_SCREEN=clean`) from the in-memory readings of `CleanSynthetic`, in both looks, dark only
/// (PT4), each named to pair with the dark mock's shot (`out/<name>.png`). Files are `frame-clean[-<state>]-1440-<look>-dark.png`:
///
/// - `frame-clean` (the first row, pdf-extract, selected: `clean`), `select` (Codex's logs and cache ticked, the review before
///   moving: `clean-select`), `select-mixed` (equipment ticked too, the review lists both places: `clean-select-mixed`),
///   `empty` (nothing to clean: `clean-empty`), `measuring` (the first scan: `clean-measuring`), `locked` (Claude Code's
///   cache, held by its session: `clean-locked`), `unknown` (Codex's unreadable logs: `clean-unknown`), `long` (a very long
///   name: `clean-long`), `logs` (Codex's logs and their buckets: `clean-logs`), `hook` (a dead Hook: `clean-hook`);
/// - with no mock pair: `failed` (the failed card), `stale` (a later scan failed: the band over the list), `worst` (huge
///   sizes, long and right-to-left names, an unreadable usage archive and a stranded move), `moving` (the review with the
///   move's progress and Cancel), `write` (the toast with Undo), `partial` ("Moved 2 of 3"), `dialog-10` (a shared
///   `~/.agents/skills` file: the confirmation names every reader and the logs it moves).
@MainActor
enum CleanShots {
    struct Shot {
        /// The name after `frame-clean`; empty for the mock's `clean`.
        let name: String
        let state: CleanSynthetic.State
        var clis = 2
        var size: CGSize = ShotRenderer.size
        /// Below 1100 wide: a row was opened, so the panel shows as the sheet (mock S96).
        var opensPanel = false
        var failed = false
        var rescanFailure: String?
        var move: CleanMoveRun.Snapshot?
        var selection: String?
        var prepare: @MainActor (CleanPageState, FrameWorld, ToastCenter, FrameRouter) -> Void = { _, _, _, _ in }
    }

    static let trashTicks: Set<String> = ["logs:codex", "codex:cache"]
    static let mixedTicks: Set<String> = trashTicks.union(["skill::pdf-extract", "skill::\(CleanSynthetic.longName)", "hook::h1@claude"])

    static func ticking(_ ids: Set<String>) -> @MainActor (CleanPageState, FrameWorld, ToastCenter, FrameRouter) -> Void {
        { state, _, _, _ in
            state.isSelecting = true
            state.ticked = ids
        }
    }

    static let shots: [Shot] = [
        Shot(name: "", state: .normal),
        Shot(name: "select", state: .normal, prepare: ticking(trashTicks)),
        Shot(name: "select-mixed", state: .normal, prepare: ticking(mixedTicks)),
        Shot(name: "empty", state: .empty),
        Shot(name: "measuring", state: .scanning),
        Shot(name: "locked", state: .normal, selection: "claude:cache"),
        Shot(name: "unknown", state: .error, selection: "logs:codex"),
        Shot(name: "long", state: .normal, selection: "skill::\(CleanSynthetic.longName)"),
        Shot(name: "logs", state: .normal, selection: "logs:codex"),
        Shot(name: "hook", state: .normal, selection: "hook::h1@claude"),
        // The compact window (`system.md` section 6): the first row opened as the sheet (`compact-clean`).
        Shot(name: "compact", state: .normal, size: ShotRenderer.compactSize, opensPanel: true),
        Shot(name: "failed", state: .normal, failed: true),
        Shot(name: "stale", state: .normal, rescanFailure: "The core stopped before it answered."),
        Shot(name: "worst", state: .worst),
        Shot(name: "moving", state: .normal,
             move: CleanMoveRun.Snapshot(isRunning: true, progress: CoreCleanProgress(phase: "moving", done: 455, total: 913, bytes: 113_000_000)),
             prepare: ticking(trashTicks)),
        Shot(name: "write", state: .normal) { _, world, toasts, _ in
            // The review's button on Codex's logs and cache, in `FrameWrite.clean`'s words with what the move reported.
            let page = CleanPage(CleanSynthetic.inputs(.normal, clis: 2), ticked: trashTicks, isSelecting: true)
            let request = page.request(world)
            let moved = world.clean.selectedBytes(Set(request.logs.map { CleanPlan.LogRow.id($0.cli) } + request.caches)) ?? 0
            toasts.show(CleanWording.done(what: nil, moved: moved, editsSettings: false), journalEntries: ["shot"], asyncUndo: {})
        },
        Shot(name: "partial", state: .normal) { _, world, toasts, _ in
            // A session opened after the scan: `clean.move` left Codex's cache in place (`CleanWording.partial`).
            let request = CleanRequest(rows: [], members: [], logs: [CoreCleanLogPick(cli: "codex", olderThanDays: CleanPlan.defaultLogAge)],
                                       caches: ["codex:cache"], groupNames: ["logs:codex": "Codex session logs", "codex:cache": "~/.codex/cache"])
            let result = CoreCleanMoveResult(
                entry: nil, moved: CoreCleanAmount(files: 301, bytes: 118_000_000),
                groups: [CoreCleanGroup(id: "logs:codex", moved: CoreCleanAmount(files: 301, bytes: 118_000_000), stayed: 0, reason: nil),
                         CoreCleanGroup(id: "codex:cache", moved: CoreCleanAmount(files: 0, bytes: 0), stayed: 214,
                                        reason: CleanLocks.cachesHeld("Codex", by: [CleanSynthetic.codexUnmeasurable.id]).message)],
                cancelled: false, trash: nil)
            toasts.show(CleanWording.partial(result, request: request, removedRows: 0, what: nil) ?? "", tone: .partial, journalEntries: ["shot"],
                        asyncUndo: {})
        },
        Shot(name: "dialog-10", state: .normal, clis: 10) { state, world, _, router in
            // pdf-extract's Codex copy is in `~/.agents/skills` at 10 CLIs, read by Cursor CLI and Amp too: the dialog names them.
            state.isSelecting = true
            state.ticked = ["skill::pdf-extract", "logs:codex"]
            let page = CleanPage(CleanSynthetic.inputs(.normal, clis: 10), ticked: state.ticked, isSelecting: true)
            state.confirming = CleanConfirmation(items: page.confirmationItems(world), request: page.request(world),
                                                 routeRevision: router.revision)
        },
    ]

    /// `frame-overlay-toast-partial-1440-…` beside `out/overlay-toast-partial.png`: the first row selected and the partial
    /// move's toast (`partial`'s write) over the list column (`SPACEVIBE_SHOT_SCREEN=overlays`, `OverlayShots`).
    static func runOverlays(into directory: URL) throws {
        guard let partial = shots.first(where: { $0.name == "partial" }) else { return }
        for choice in ShotRenderer.appearances {
            for look in ShotRenderer.frameLooks {
                try write(partial, look: look, choice: choice, into: directory, stem: "frame-overlay-toast-partial")
            }
        }
    }

    static func run(into directory: URL) throws {
        for shot in shots {
            for choice in ShotRenderer.appearances {
                for look in ShotRenderer.frameLooks {
                    try write(shot, look: look, choice: choice, into: directory)
                }
            }
        }
    }

    private static func write(_ shot: Shot, look: MaterialLook, choice: AppearanceChoice, into directory: URL, stem: String? = nil) throws {
        var inputs = CleanSynthetic.inputs(shot.state, clis: shot.clis, move: shot.move)
        let toasts = ToastCenter(announce: false)
        let state = CleanPageState()
        let env = AppEnvironment.shared
        // The shot owns the frame's model, so a dialog it prepares records the revision of the router that draws it.
        let model = FrameModel(core: env.goCore, toasts: env.toasts, route: FrameRoute(page: .clean))
        shot.prepare(state, inputs.world, toasts, model.router)
        if shot.failed {
            inputs = CleanInputs(world: inputs.world, figure: .failed,
                                 failure: "The core stopped before it answered. SpaceVibe starts it again on the next refresh.", now: inputs.now)
        }
        inputs.rescanFailure = shot.rescanFailure
        // What the page does on opening (RD44, `frameFirstRowSelection`), which `ImageRenderer` never runs.
        let shown = CleanPage(inputs, ticked: state.ticked, isSelecting: state.isSelecting, move: inputs.move ?? .idle)
        inputs.selection = shown.isSelecting ? nil : FrameFirstRow.selection(current: shot.selection, rows: shown.order)
        let fixed = inputs
        let view = AppFrame(model: model, look: look, sidebarValues: InboxShots.sidebar(fixed.world), inspectorOpen: shot.opensPanel,
                            windowSize: shot.size) { page, model in
            page == .clean ? .clean(model: model, fixed: fixed, state: state) : .notBuilt(page)
        }
        .spaceVibeRoot(appearance: AppearanceStore(forced: choice), toasts: toasts, env: env)
        .frame(width: shot.size.width, height: shot.size.height)
        let name = stem ?? (shot.name.isEmpty ? "frame-clean" : "frame-clean-\(shot.name)")
        try ShotRenderer.write(view, name: "\(name)-\(Int(shot.size.width))-\(look)", choice: choice, to: directory)
    }
}
