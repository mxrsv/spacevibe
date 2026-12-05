import SwiftUI

/// The Rules shots (`SPACEVIBE_SHOT_SCREEN=rules`) from the in-memory engine `RulesShotCore`, in both looks, dark only (PT4),
/// each named to pair with the dark mock's shot (`out/<name>.png`). Files are `frame-rules[-<state>]-1440-<look>-dark.png`:
///
/// - `frame-rules` (spacevibe-academy's shared file selected: `rules`), `idle` (the panel closed: the wide allows,
///   `rules-idle`), `global` (the global file selected, its rules scrolling in the panel: `rules-global`), `codex` (Codex's
///   read-only summary: `rules-codex`);
/// - with no mock pair: `select` (select mode, two rules ticked: Remove 2 Rules), `scanning`, `failed`, `stale` (the shared
///   states sheet), `problem` (settings.json does not parse), `add` (the Add Rule sheet), `write` (the toast with Undo),
///   `refused` (the core's refusal toast).
@MainActor
enum RulesFrameShots {
    struct Shot {
        /// The name after `frame-rules`; empty for the mock's `rules`.
        let name: String
        let scenario: RulesShotCore.Scenario
        var size: CGSize = ShotRenderer.size
        /// Below 1100 wide: a row was opened, so the panel shows as the sheet (mock S96).
        var opensPanel = false
        var prepare: @MainActor (FrameModel, RulesPageState) async -> Void = { _, _ in }
    }

    static let academy = RulesFileRow.id(.shared(RulesShotCore.dir("spacevibe-academy")))

    static let shots: [Shot] = [
        Shot(name: "", scenario: .normal) { _, state in state.select(academy) },
        Shot(name: "idle", scenario: .normal) { _, state in state.closePanel() },
        Shot(name: "global", scenario: .normal) { _, state in state.select(RulesFileRow.id(.global)) },
        Shot(name: "codex", scenario: .normal) { _, state in state.select(RulesReadOnlyRow.id(RulesReadOnlyPage.codexID)) },
        Shot(name: "select", scenario: .normal) { _, state in
            state.select(academy)
            state.setSelecting(true)
            for row in (state.list()?.rows ?? []).suffix(2) { state.toggle(row.id) }
        },
        Shot(name: "scanning", scenario: .scanning),
        Shot(name: "failed", scenario: .failed),
        Shot(name: "stale", scenario: .stale) { model, state in
            await model.store.refresh(force: true)
            state.select(academy)
        },
        Shot(name: "problem", scenario: .problem) { _, state in state.select(RulesFileRow.id(.global)) },
        Shot(name: "add", scenario: .normal) { _, state in
            state.select(academy)
            state.openAdd()
            state.addDraft?.text = "Bash(git log:*)"
        },
        Shot(name: "write", scenario: .normal) { model, state in await changeWide(model: model, state: state) },
        Shot(name: "refused", scenario: .refused) { model, state in await changeWide(model: model, state: state) },
        // No mock pair: the compact window with the shared file opened as the sheet (`system.md` section 6).
        Shot(name: "compact", scenario: .normal, size: ShotRenderer.compactSize, opensPanel: true) { _, state in state.select(academy) },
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
        let core = RulesShotCore(shot.scenario)
        let toasts = ToastCenter(announce: false)
        let env = AppEnvironment(toasts: toasts, makeCoreClient: { core })
        let model = FrameModel(core: core, toasts: toasts, route: FrameRoute(page: .rules))
        let state = RulesPageState.of(model)
        // `ImageRenderer` runs no `.task`: the store is started here and the run loop spun until it has read.
        var ready = false
        Task { @MainActor in
            Task { await model.store.start() }
            try? await Task.sleep(for: .milliseconds(1))
            await waitForReads(model)
            // What the page does on opening (RD44, `frameFirstRowSelection`), which `ImageRenderer` never runs.
            if let list = state.list() { model.router.keepSelection(onPage: .rules, among: list.visibleIDs) { state.select($0) } }
            await shot.prepare(model, state)
            ready = true
        }
        try ShotHarness.wait("the Rules shot \(shot.name)") { ready }
        let view = AppFrame(model: model, look: look, sidebarValues: .from(model.store), inspectorOpen: shot.opensPanel, windowSize: shot.size)
            .spaceVibeRoot(appearance: AppearanceStore(forced: choice), toasts: toasts, env: env)
            .frame(width: shot.size.width, height: shot.size.height)
        let name = shot.name.isEmpty ? "frame-rules" : "frame-rules-\(shot.name)"
        try ShotRenderer.write(view, name: "\(name)-\(Int(shot.size.width))-\(look)", choice: choice, to: directory)
    }

    /// Until the global file and every project file answered or failed (a scanning core never answers, so it is not waited
    /// for long).
    private static func waitForReads(_ model: FrameModel) async {
        for _ in 0..<200 {
            let rules = model.store.states.filter { if case .rules = $0.key { true } else { false } }
            if let global = model.store.states[.rules(.global)], global != .loading, rules.count > 1,
               rules.values.allSatisfy({ $0 != .loading }) { return }
            if case .failed = model.store.states[.rules(.global)] { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    /// The panel's Change 2 Wide Allows to Ask on spacevibe-academy's shared file.
    private static func changeWide(model: FrameModel, state: RulesPageState) async {
        state.select(academy)
        guard let file = state.list()?.shown else { return }
        await model.writes.perform(.changeVerdicts(file.wideRules.map(\.rule), to: .ask, in: file.file,
                                                   label: RulesWriteWording.changedWide(file.wideRules.map(\.rule), in: file.fileName)))
    }
}
