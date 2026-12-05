import SwiftUI

/// The Hooks shots (`SPACEVIBE_SHOT_SCREEN=hooks`) from the in-memory engine `HooksShotCore` (the dark mock's Hook set,
/// synthetic names only, S-R2), in both looks, dark only (PT4), each named to pair with the dark mock's shot
/// (`out/<name>.png`). Files are `frame-hooks[-<state>]-1440-<look>-dark.png`:
///
/// - `frame-hooks` (the dead `notify.sh` on Stop selected: `hooks`), `idle` (nothing selected, the task lists:
///   `hooks-idle`), `dead` (the second dead Hook: `hooks-dead`), `errors` (prettier with errors in 7 days: `hooks-errors`),
///   `codex` (the Codex Hook, runs unmeasurable: `hooks-codex`), `project` (the read-only project Hook: `hooks-project`);
/// - with no mock pair: `scanning` (the scan counts: skeleton runs and the reading foot), `failed` (the failed card),
///   `stale` (a later read failed: the banner over the list), `unreadable` (`~/.codex` unreadable), `empty`, `select` (two
///   dead Hooks ticked, the review), `write` (Remove Hook: the toast with Undo), `refused` (the core's refusal), `worst`
///   (break-ui data), `many` (10 agents: the foot names those without Hooks).
@MainActor
enum HooksFrameShots {
    struct Shot {
        /// The name after `frame-hooks`; empty for the mock's `hooks`.
        let name: String
        let scenario: HooksShotCore.Scenario
        var size: CGSize = ShotRenderer.size
        /// Below 1100 wide: a row was opened, so the panel shows as the sheet (mock S96).
        var opensPanel = false
        var prepare: @MainActor (FrameModel, HooksPageState) async -> Void = { _, _ in }
    }

    /// Selects the row whose command is `command` (and whose agent is `cli`).
    static func selecting(_ command: String, cli: String = "claude") -> @MainActor (FrameModel, HooksPageState) async -> Void {
        { _, state in
            if let row = state.list().all.first(where: { $0.command == command && $0.cli == cli }) { state.select(row.id) }
        }
    }

    static let shots: [Shot] = [
        Shot(name: "", scenario: .normal, prepare: selecting("~/old-dotfiles/notify.sh")),
        Shot(name: "idle", scenario: .normal) { _, state in state.closePanel() },
        Shot(name: "dead", scenario: .normal, prepare: selecting("~/tools/tsc-watch.sh")),
        Shot(name: "errors", scenario: .normal, prepare: selecting("prettier --write \"$FILE\"")),
        Shot(name: "codex", scenario: .normal, prepare: selecting("~/.codex/hooks/notify-done.sh", cli: "codex")),
        Shot(name: "project", scenario: .normal, prepare: selecting("echo checked")),
        Shot(name: "scanning", scenario: .scanning),
        Shot(name: "failed", scenario: .failed),
        Shot(name: "stale", scenario: .stale) { model, _ in await model.store.refresh(force: true) },
        Shot(name: "unreadable", scenario: .error),
        Shot(name: "empty", scenario: .empty),
        Shot(name: "select", scenario: .normal) { _, state in
            state.setSelecting(true)
            for row in state.list().deadRows { state.toggle(row.id) }
        },
        Shot(name: "write", scenario: .normal) { model, state in await remove("~/old-dotfiles/notify.sh", model: model, state: state) },
        Shot(name: "refused", scenario: .refused) { model, state in await remove("~/old-dotfiles/notify.sh", model: model, state: state) },
        Shot(name: "worst", scenario: .worst),
        Shot(name: "many", scenario: .many),
        // No mock pair: the compact window with the first dead Hook opened as the sheet (`system.md` section 6).
        Shot(name: "compact", scenario: .normal, size: ShotRenderer.compactSize, opensPanel: true, prepare: selecting("~/old-dotfiles/notify.sh")),
    ]

    static func run(into directory: URL) throws {
        for shot in shots {
            for choice in ShotRenderer.appearances {
                for look in ShotRenderer.frameLooks {
                    try write(shot, look: look, choice: choice, into: directory)
                }
            }
        }
    }

    private static func write(_ shot: Shot, look: MaterialLook, choice: AppearanceChoice, into directory: URL) throws {
        let core = HooksShotCore(shot.scenario)
        let toasts = ToastCenter(announce: false)
        let env = AppEnvironment(toasts: toasts, makeCoreClient: { core })
        let model = FrameModel(core: core, toasts: toasts, route: FrameRoute(page: .hooks))
        let state = HooksPageState.of(model)
        // `ImageRenderer` runs no `.task`: the store is started here and the run loop spun until it has read.
        var ready = false
        Task { @MainActor in
            Task { await model.store.start() }
            try? await Task.sleep(for: .milliseconds(1))
            try? await waitForReads(model)
            if shot.scenario == .stale { core.failLaterReads() }
            // What the page does on opening (RD44, mock S70: the first dead Hook), which `ImageRenderer` never runs.
            keepSelection(model, state)
            await shot.prepare(model, state)
            keepSelection(model, state)
            ready = true
        }
        try ShotHarness.wait("the Hooks shot \(shot.name)") { ready }
        let view = AppFrame(model: model, look: look, sidebarValues: .from(model.store), inspectorOpen: shot.opensPanel, windowSize: shot.size)
            .spaceVibeRoot(appearance: AppearanceStore(forced: choice), toasts: toasts, env: env)
            .frame(width: shot.size.width, height: shot.size.height)
        let name = shot.name.isEmpty ? "frame-hooks" : "frame-hooks-\(shot.name)"
        try ShotRenderer.write(view, name: "\(name)-\(Int(shot.size.width))-\(look)", choice: choice, to: directory)
    }

    /// Until `loadout.rows` answered or failed (a scanning core never finishes its scan, so the scan is not waited for).
    private static func waitForReads(_ model: FrameModel) async throws {
        for _ in 0..<500 {
            if model.store.states[.loadout] != nil, model.store.states[.loadout] != .loading { return }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    private static func keepSelection(_ model: FrameModel, _ state: HooksPageState) {
        let list = state.list()
        let rows = state.isPanelClosed || list.view.isSelecting ? [] : list.openingOrder
        model.router.keepSelection(onPage: .hooks, among: rows) { state.select($0) }
    }

    private static func remove(_ command: String, model: FrameModel, state: HooksPageState) async {
        guard let row = state.list().all.first(where: { $0.command == command }),
              let write = HooksRemoval.write([row], registry: model.store.snapshot.registry) else { return }
        state.select(row.id)
        await model.writes.perform(write)
    }
}
