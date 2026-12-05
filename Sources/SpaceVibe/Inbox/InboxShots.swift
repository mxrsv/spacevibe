import SwiftUI

/// The Inbox shots (`SPACEVIBE_SHOT_SCREEN=inbox`) from the in-memory readings of `InboxSynthetic`, in both looks, dark only
/// (PT4), each named to pair with the dark mock's shot (`out/<name>.png`). Files are
/// `frame-inbox[-<state>]-1440-<look>-dark.png`:
///
/// - `frame-inbox` (the first finding, a dead Hook, selected: `inbox`), `kept` (the kept foot open: `inbox-kept`), `filter`
///   (the Control tile filters the list, the failing Hook selected: `inbox-filter`), `skill` (a Never ran Skill:
///   `inbox-skill`), `balance` (the Balance gap: `inbox-balance`), `hook` (the failing Hook: `inbox-hook`), `rule` (a wide
///   allow in a project: `inbox-rule`), `window` (the Window behind pace: `inbox-window`), `session` (the waiting session:
///   `inbox-session`), `clear` (nothing needs you, one kept finding: `inbox-clear`);
/// - `scanning`, `failed`, `unreadable` (the shared states sheet: `states-scanning`, `states-failed`; an unreadable Codex
///   folder shows the band over the list, as `states-stale` draws it);
/// - `dialog-10` (a shared `~/.agents/skills` file at 10 CLIs: the confirmation names every reader), `write` (a removal's
///   toast with Undo), `refused` (the core's 409 sentence with Reload).
///
/// The normal shots carry two kept findings (`InboxSynthetic.world(withKept:)`), so the foot reads "2 kept" as in the mock.
@MainActor
enum InboxShots {
    struct Shot {
        /// The name after `frame-inbox`; empty for the mock's `inbox`.
        let name: String
        let state: InboxSynthetic.State
        var clis = 2
        var size: CGSize = ShotRenderer.size
        /// Below 1100 wide: a row was opened, so the panel shows as the sheet (mock S96).
        var opensPanel = false
        var withKept = false
        /// The read failed (the store's `failedEmpty`): the failed card alone.
        var failed = false
        var selection: (FrameWorld) -> String? = { _ in nil }
        var prepare: @MainActor (InboxPageState, FrameWorld, ToastCenter, FrameRouter) -> Void = { _, _, _, _ in }
    }

    static let skill = "skill::pdf-extract"
    static let longSkill = "skill::changelog-writer"
    static let failingHook = "hook::h4@claude:fail"

    static let shots: [Shot] = [
        Shot(name: "", state: .normal, withKept: true),
        Shot(name: "kept", state: .normal, withKept: true, prepare: { state, _, _, _ in state.showsKept = true }),
        Shot(name: "filter", state: .normal, withKept: true, selection: { _ in failingHook },
             prepare: { state, _, _, _ in state.filter(.control) }),
        Shot(name: "skill", state: .normal, withKept: true, selection: { world in
            world.findings.contains { $0.id == longSkill } ? longSkill : skill
        }),
        Shot(name: "balance", state: .normal, withKept: true, selection: { world in world.findings.first { $0.job == .balance }?.id }),
        Shot(name: "hook", state: .normal, withKept: true, selection: { _ in failingHook }),
        Shot(name: "rule", state: .normal, withKept: true, selection: { world in
            world.findings.first { $0.id.hasPrefix("R:\(InboxSynthetic.project):") }?.id
        }),
        Shot(name: "window", state: .normal, withKept: true, selection: { world in
            world.findings.first { $0.job == .watch && $0.id.hasPrefix("W:") }?.id
        }),
        Shot(name: "session", state: .normal, withKept: true, selection: { _ in "S:claude:s-waiting" }),
        Shot(name: "clear", state: .empty),
        // The compact window (`system.md` section 6): at the docking edge the panel is still docked; below it the first
        // finding opened as the sheet.
        Shot(name: "compact", state: .normal, size: ShotRenderer.dockingSize, withKept: true),
        Shot(name: "compact-sheet", state: .normal, size: ShotRenderer.compactSize, opensPanel: true, withKept: true),
        Shot(name: "scanning", state: .scanning),
        Shot(name: "failed", state: .normal, failed: true),
        Shot(name: "unreadable", state: .error),
        Shot(name: "write", state: .normal, prepare: { _, world, toasts, _ in
            // What `FrameWrites` shows once the core removed the Hook from Claude Code (`removeMany`'s toast, with Undo).
            let rows = world.rows.filter { $0.id == "hook::h1@claude" }
            toasts.show(FrameWrite.removedMany(rows, lost: ["claude"], registry: world.snapshot.registry), journalEntries: ["shot"], asyncUndo: {})
        }),
        Shot(name: "refused", state: .normal, prepare: { _, _, toasts, _ in
            // The core's 409 when the file changed under the edit (`mutate/file-edit.go`), in the refused-write toast.
            FrameWrites.showRefused("~/.claude/settings.json changed while SpaceVibe was editing it, so it was left alone. Try again.",
                                    on: toasts) {}
        }),
        Shot(name: "dialog-10", state: .normal, clis: 10, prepare: { state, world, _, router in
            guard let row = world.rows.first(where: { $0.id == skill }) else { return }
            let wording = InboxWording(world: world, now: InboxSynthetic.now)
            // Opened on the router the frame draws with, as the page opens it: the region shows it while the revision holds.
            state.confirming = InboxConfirmation(items: [InboxActions.item(row, losers: wording.losers(row).map(wording.name))],
                                                 write: .removeMany([row], registry: world.snapshot.registry), rowIDs: [row.id],
                                                 routeRevision: router.revision)
        }),
    ]

    /// A host app for every session but the worst state's, which has none (tmux, ssh): "Terminal app not found".
    static func host(_ state: InboxSynthetic.State) -> InboxHost {
        InboxHost(hostApp: { pid in state == .worst ? nil : HostApp(pid: pid_t(pid), bundleIdentifier: "com.example.terminal", name: "Terminal") },
                  activate: { _ in true })
    }

    static func figure(_ world: FrameWorld) -> PageFigure { world.figure(for: .inbox, loading: [], failed: []) }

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
        let world = InboxSynthetic.world(shot.state, clis: shot.clis, withKept: shot.withKept)
        let toasts = ToastCenter(announce: false)
        let state = InboxPageState()
        let env = AppEnvironment.shared
        // The shot owns the frame's model, so a dialog it prepares records the revision of the router that draws it.
        let model = FrameModel(core: env.goCore, toasts: env.toasts, route: FrameRoute(page: .inbox))
        shot.prepare(state, world, toasts, model.router)
        let figure: PageFigure = shot.failed ? .failed : figure(world)
        let failure = shot.failed ? "The core stopped before it answered. SpaceVibe starts it again on the next refresh." : nil
        // What the page does on opening (RD44, `frameFirstRowSelection`), which `ImageRenderer` never runs.
        let shown = InboxPage(world: world, figure: figure, failure: failure, ticked: state.ticked, showsKept: state.showsKept,
                              only: state.only, cli: state.cli, now: InboxSynthetic.now)
        let selection = FrameFirstRow.selection(current: shot.selection(world), rows: shown.order)
        let inputs = InboxInputs(world: world, figure: figure, failure: failure, now: InboxSynthetic.now, selection: selection)
        let view = AppFrame(model: model, look: look, sidebarValues: sidebar(world, state: shot.state), inspectorOpen: shot.opensPanel,
                            windowSize: shot.size) { page, model in
            page == .inbox ? .inbox(model: model, fixed: inputs, host: host(shot.state), state: state) : .notBuilt(page)
        }
        .spaceVibeRoot(appearance: AppearanceStore(forced: choice), toasts: toasts, env: env)
        .frame(width: shot.size.width, height: shot.size.height)
        let name = shot.name.isEmpty ? "frame-inbox" : "frame-inbox-\(shot.name)"
        try ShotRenderer.write(view, name: "\(name)-\(Int(shot.size.width))-\(look)", choice: choice, to: directory)
    }

    /// The sidebar of an Inbox shot: the same world with the Clean scan the store reads at launch (RD45), so Clean shows its
    /// figure as on every page.
    static func sidebar(_ world: FrameWorld, state: InboxSynthetic.State) -> FrameSidebarValues {
        let clean: CleanSynthetic.State = switch state {
        case .empty: .empty
        case .scanning: .scanning
        case .error: .error
        case .worst: .worst
        default: .normal
        }
        var snapshot = world.snapshot
        snapshot.clean = CleanSynthetic.scan(clean)
        return sidebar(FrameWorld(snapshot: snapshot, facts: world.facts, now: InboxSynthetic.now))
    }

    /// The sidebar's values from the same world (AR3: hero and sidebar read one figure).
    static func sidebar(_ world: FrameWorld) -> FrameSidebarValues {
        let critical = world.findings.filter { $0.severity == .critical }.count
        let values = FramePage.allCases.map { page in
            (page, FrameSidebarValue(figure: world.figure(for: page, loading: [], failed: []), page: page,
                                     criticalCount: page == .inbox ? critical : 0))
        }
        return FrameSidebarValues(values: Dictionary(uniqueKeysWithValues: values))
    }
}
