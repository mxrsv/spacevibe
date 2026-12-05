import SwiftUI

/// The Skills and Subagents shots (`SPACEVIBE_SHOT_SCREEN=skills` or `subagents`) from the in-memory engine `EquipShotCore`,
/// in both looks, dark only (PT4), each named after the mock shot it pairs with (`out/<name>.png` of the dark mock set). Files
/// are `frame-<page>-<state>-1440-<look>-dark.png`:
///
/// - Skills: `c` (the top row, lint-fixer, selected: the mock's `skills-c`), `c-idle` (the panel closed: the two task lists,
///   `skills-c-idle`), `c-select` (select mode, two Never used rows ticked: the removal review, `skills-c-select`),
///   `c-unused` (the Never used pill on, pdf-extract selected: `skills-c-unused`), `c-add` (a Worth adding row selected:
///   `skills-c-add`);
/// - Subagents (`frame-subagents[-<state>]-1440-…`, beside `subagents[-<state>].png`): no state (rank 1, test-runner, in one
///   agent), `idle`, `copy` (rank 3, docs-writer), `both` (code-reviewer, in both agents: the Sessions split), `never`
///   (db-migrator, never ran, editable), `readonly` (api-reviewer, a project subagent), and `select` (two rows ticked);
/// - `scanning`, `failed`, `stale` (the shared states sheet: `states-scanning`, `states-failed`, `states-stale`);
/// - `sheet` (the panel's Remove: the per-CLI sheet), `write` (an agent's Add pressed: the toast with Undo), `refused` (the
///   core's refusal toast), `six-illustration` and `worst-ten-illustration` (RD42: more agents than the core reads today, and
///   the break-ui data).
///
/// `overlayShots` (drawn by `SPACEVIBE_SHOT_SCREEN=overlays`, `OverlayShots`): `frame-overlay-undo-1440-…` (pdf-extract removed
/// from every agent through the per-CLI sheet, nothing selected: the toast with Undo, `out/overlay-undo.png`) and
/// `frame-overlay-menu-1440-…` (the All agents menu open over the idle panel, `out/overlay-menu.png`).
@MainActor
enum EquipFrameShots {
    struct Shot {
        let name: String
        let scenario: EquipShotCore.Scenario
        var size: CGSize = ShotRenderer.size
        /// Below 1100 wide: a row was opened, so the panel shows as the sheet (mock S96).
        var opensPanel = false
        /// Hide Sidebar pressed (RD47).
        var sidebarHidden = false
        /// The file name before the width when it is not `frame-<page>-<name>` (an overlay shot).
        var fileStem: String?
        var prepare: @MainActor (FrameModel, EquipPageState) async -> Void = { _, _ in }
    }

    /// The rows the shots act on: the top one, a Never ran one, a long-named Never ran one and a Worth adding one.
    static func top(_ kind: CoreKind) -> String { kind == .skill ? "skill::lint-fixer" : "agent::test-runner" }
    static func neverRan(_ kind: CoreKind) -> String { kind == .skill ? "skill::pdf-extract" : "agent::db-migrator" }
    static func neverRanLong(_ kind: CoreKind) -> String { kind == .skill ? "skill::changelog-writer" : "agent::db-migrator" }
    static func worth(_ kind: CoreKind) -> String { kind == .skill ? "skill::review-pr" : "agent::release-captain" }

    static func shots(_ kind: EquipKind) -> [Shot] {
        let top = top(kind.kind), never = neverRan(kind.kind), long = neverRanLong(kind.kind), worth = worth(kind.kind)
        let pageStates: [Shot] = kind.variant == .skills ? skillStates(top: top, never: never, long: long, worth: worth) : [
            Shot(name: "", scenario: .normal) { _, state in state.select(top) },
            Shot(name: "idle", scenario: .normal) { _, state in state.closePanel() },
            Shot(name: "copy", scenario: .normal) { _, state in state.select("agent::docs-writer") },
            Shot(name: "both", scenario: .normal) { _, state in state.select("agent::code-reviewer") },
            Shot(name: "never", scenario: .normal) { _, state in state.select(never) },
            // A project row's id carries its project, so it is found by name.
            Shot(name: "readonly", scenario: .normal) { _, state in state.select(state.list().all.first { $0.name == "api-reviewer" }?.id) },
            Shot(name: "select", scenario: .normal) { _, state in
                state.setSelecting(true)
                for id in [never, "agent::security-scan"] { state.toggle(id) }
            },
            // No mock pair: the compact window with the top row opened as the sheet (`system.md` section 6).
            Shot(name: "compact", scenario: .normal, size: ShotRenderer.compactSize, opensPanel: true) { _, state in state.select(top) },
        ]
        return pageStates + [
            Shot(name: "scanning", scenario: .scanning),
            Shot(name: "failed", scenario: .failed),
            Shot(name: "stale", scenario: .stale) { model, state in
                await model.store.refresh(force: true)
                state.select(top)
            },
            Shot(name: "sheet", scenario: .normal) { _, state in
                state.select(top)
                state.openSheet(.remove, rows: [top])
            },
            Shot(name: "write", scenario: .normal) { _, state in await addFirst(worth, state: state) },
            Shot(name: "refused", scenario: .refused) { _, state in await refuse(kind.kind, state: state) },
            Shot(name: "six-illustration", scenario: .six) { _, state in state.select(top) },
            // The mock's worst state selects the first row whose name is longer than 40 (`defSel`, `c-inbox-equip.js`).
            Shot(name: "worst-ten-illustration", scenario: .worst) { _, state in
                let all = state.list().all
                state.select((all.first { $0.name.count > 40 } ?? all.first)?.id)
            },
        ]
    }

    /// The Skills page's own states (mock option C).
    private static func skillStates(top: String, never: String, long: String, worth: String) -> [Shot] {
        [
            Shot(name: "c", scenario: .normal) { _, state in state.select(top) },
            Shot(name: "c-idle", scenario: .normal) { _, state in state.closePanel() },
            Shot(name: "c-select", scenario: .normal) { _, state in
                state.setSelecting(true)
                for id in Set([never, long]) { state.toggle(id) }
            },
            Shot(name: "c-unused", scenario: .normal) { _, state in
                state.filter(.neverRan)
                state.select(never)
            },
            Shot(name: "c-add", scenario: .normal) { _, state in state.select(worth) },
            // The compact window (`system.md` section 6): the top row opened as the sheet, the idle list, the long name opened.
            Shot(name: "compact", scenario: .normal, size: ShotRenderer.compactSize, opensPanel: true) { _, state in state.select(top) },
            Shot(name: "compact-idle", scenario: .normal, size: ShotRenderer.compactSize) { _, state in state.closePanel() },
            Shot(name: "compact-long", scenario: .long, size: ShotRenderer.compactSize, opensPanel: true) { _, state in
                state.select("skill::\(EquipShotData.longSkillName)")
            },
        ]
    }

    /// The overlays the mock draws over Skills (`overlay-undo`, `overlay-menu`).
    static let overlayShots: [Shot] = [
        Shot(name: "undo", scenario: .normal, fileStem: "frame-overlay-undo") { _, state in
            // The mock's removal: every copy of pdf-extract, through the per-CLI sheet's Remove, then nothing selected.
            let never = neverRan(.skill)
            state.select(never)
            state.openSheet(.remove, rows: [never])
            for toggle in state.list().row(never)?.toggles ?? [] where toggle.isOn && toggle.isToggle { state.sheetToggle(toggle.cli.id) }
            await state.confirmSheet()?.value
            state.closePanel()
        },
        Shot(name: "menu", scenario: .normal, fileStem: "frame-overlay-menu") { _, state in
            state.closePanel()
            state.isCLIMenuOpen = true
        },
    ]

    /// The shared states sheet (`StatesShots`): Skills' scanning, failed and stale shots as `frame-states-<state>-1440-…`,
    /// beside `out/states-<state>.png`.
    static func runStates(into directory: URL) throws {
        for shot in shots(.skills) where ["scanning", "failed", "stale"].contains(shot.name) {
            var states = shot
            states.fileStem = "frame-states-\(shot.name)"
            for choice in ShotRenderer.appearances {
                for look in ShotRenderer.frameLooks {
                    try write(states, kind: .skills, look: look, choice: choice, into: directory)
                }
            }
        }
    }

    static func runOverlays(into directory: URL) throws {
        for shot in overlayShots {
            for choice in ShotRenderer.appearances {
                for look in ShotRenderer.frameLooks {
                    try write(shot, kind: .skills, look: look, choice: choice, into: directory)
                }
            }
        }
    }

    static func run(_ kind: EquipKind, into directory: URL) throws {
        for shot in shots(kind) {
            for choice in ShotRenderer.appearances {
                for look in ShotRenderer.frameLooks {
                    try write(shot, kind: kind, look: look, choice: choice, into: directory)
                }
            }
        }
    }

    private static func write(_ shot: Shot, kind: EquipKind, look: MaterialLook, choice: AppearanceChoice, into directory: URL) throws {
        let core = EquipShotCore(shot.scenario, kind: kind.kind)
        let toasts = ToastCenter(announce: false)
        let env = AppEnvironment(toasts: toasts, makeCoreClient: { core })
        let model = FrameModel(core: core, toasts: toasts, route: FrameRoute(page: kind.page))
        let state = EquipPageState.of(model, kind: kind)
        // `ImageRenderer` runs no `.task`: the store is started here and the run loop spun until it has read.
        var ready = false
        Task { @MainActor in
            Task { await model.store.start() }
            try? await Task.sleep(for: .milliseconds(1))
            try? await waitForReads(model)
            if shot.scenario == .stale { core.failLaterReads() }
            // What the page does on opening (RD44, `frameFirstRowSelection`), which `ImageRenderer` never runs.
            model.router.keepSelection(onPage: kind.page, among: state.list().visible.map(\.id)) { state.select($0) }
            await shot.prepare(model, state)
            ready = true
        }
        try ShotHarness.wait("the \(kind.page.title) shot \(shot.name)") { ready }
        let view = AppFrame(model: model, look: look, sidebarValues: .from(model.store), sidebarHidden: shot.sidebarHidden,
                            inspectorOpen: shot.opensPanel, windowSize: shot.size)
            .spaceVibeRoot(appearance: AppearanceStore(forced: choice), toasts: toasts, env: env)
            .frame(width: shot.size.width, height: shot.size.height)
        let stem = shot.fileStem ?? ["frame", kind.page.rawValue, shot.name].filter { !$0.isEmpty }.joined(separator: "-")
        try ShotRenderer.write(view, name: "\(stem)-\(Int(shot.size.width))-\(look)", choice: choice, to: directory)
    }

    /// Until `loadout.rows` answered or failed (a scanning core never finishes its scan, so the scan is not waited for).
    private static func waitForReads(_ model: FrameModel) async throws {
        for _ in 0..<500 {
            if model.store.states[.loadout] != nil, model.store.states[.loadout] != .loading { return }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    /// Presses the panel's Add of the first agent row `id` lacks, as the agent block's Add does.
    private static func addFirst(_ id: String, state: EquipPageState) async {
        state.select(id)
        guard let row = state.list().row(id), let toggle = row.toggles.first(where: { !$0.isOn && $0.isToggle }) else { return }
        await state.press(toggle, on: row, from: .tile)?.value
    }

    private static func press(_ id: String, cli: String, state: EquipPageState) async {
        guard let row = state.list().row(id), let toggle = row.toggles.first(where: { $0.cli.id == cli }) else { return }
        state.select(id)
        await state.press(toggle, on: row, from: .tile)?.value
    }

    /// The refused write of the mock's `writefail`: Skills adds a skill Codex does not have (`changelog-writer`, Claude Code only)
    /// to Codex; Subagents removes `release-captain` (Codex only, so its last copy: through `Remove…`). The core's sentence names
    /// that item, so the toast never names one the page shows as already on.
    private static func refuse(_ kind: CoreKind, state: EquipPageState) async {
        if kind == .skill {
            await press(refusedSkill, cli: "codex", state: state)
        } else {
            state.select(refusedSubagent)
            state.openSheet(.remove, rows: [refusedSubagent])
            state.sheetToggle("codex")
            await state.confirmSheet()?.value
        }
    }

    static let refusedSkill = "skill::changelog-writer"
    static let refusedSubagent = "agent::release-captain"
}
