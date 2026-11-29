import SwiftUI

/// The redesign's Agents page shots (`SPACEVIBE_REDESIGN=1 SPACEVIBE_SHOT_SCREEN=agents`), beside the mock's `agents-config`:
/// every state the page has, from the in-memory engine `EquipShotCore`, in both looks and appearances. Files are
/// `frame-agents-<state>-<look>-<appearance>.png`:
///
/// - `normal-1440`: the five agents of pass one, Antigravity CLI not found, three pinned, Cursor CLI tracked and suggested for a pin;
/// - `ten-illustration-1440`: the mock's ten agents (seven found, six tracked, five pinned), an illustration of pass two;
/// - `replace-ten-illustration`: Pin on a sixth asks which pinned agent it replaces; `untrack`: stopping tracking a pinned agent asks once;
/// - `pinned-pill`: the Pinned pill chosen; `none-pinned`: nothing pinned; `skills-none-pinned`: the Skills page then;
/// - `normal-1000`: a narrow window; `failed`: `clis.state` refused; `skills-unreadable`: the Skills page then.
///
/// Drag to reorder and the search field are not drawn by `ImageRenderer`; the tests cover their logic.
@MainActor
enum AgentsFrameShots {
    struct Shot {
        let name: String
        var page: FramePage = .agents
        var width: CGFloat = 1440
        var registry: [CoreRegistryCLI] = AgentsFrameShots.five
        var agents: CoreAgentsState?
        var failure: String?
        var prepare: @MainActor (FrameModel, AgentsScreenState) -> Void = { _, _ in }
    }

    /// The registry of pass one, as the core lists it (`cliregistry`).
    static let five: [CoreRegistryCLI] = [
        CoreRegistryCLI(id: "claude", name: "Claude Code", supports: supports(full: true)),
        CoreRegistryCLI(id: "codex", name: "Codex", supports: supports(full: true)),
        CoreRegistryCLI(id: "opencode", name: "OpenCode", supports: supports(full: false)),
        CoreRegistryCLI(id: "cursor", name: "Cursor CLI", supports: supports(full: false)),
        CoreRegistryCLI(id: "antigravity", name: "Antigravity CLI", supports: supports(full: false)),
    ]

    /// MC4's ten in the mock's order, synthetic beyond the five: what the page holds once pass two adds them.
    static let ten: [CoreRegistryCLI] = five + [
        ("copilot", "Copilot CLI"), ("goose", "Goose"), ("qwen", "Qwen Code"), ("cline", "Cline CLI"), ("droid", "Droid"),
    ].map { CoreRegistryCLI(id: $0.0, name: $0.1, supports: supports(full: false)) }

    private static func supports(full: Bool) -> CoreRegistrySupports {
        CoreRegistrySupports(skill: true, agent: full, hook: full, rule: full, logs: full, limits: full)
    }

    /// Each agent's own skills folder: the core's for the five (`roots.go`), the mock's (`data.md`) for the others.
    static let folders = [
        "claude": "~/.claude/skills", "codex": "~/.codex/skills", "opencode": "~/.config/opencode/skills",
        "cursor": "~/.cursor/skills", "antigravity": "~/.gemini/antigravity-cli/skills", "copilot": "~/.copilot/skills",
        "goose": "~/.config/goose/skills", "qwen": "~/.qwen/skills", "cline": "~/.cline/skills", "droid": "~/.factory/skills",
    ]

    private static func state(_ registry: [CoreRegistryCLI], found: Set<String>, pinned: [String]) -> CoreAgentsState {
        var state = CoreAgentsState.firstLaunch(registry, found: found, pinned: pinned)
        for index in state.agents.indices { state.agents[index].skills = folders[state.agents[index].id] ?? state.agents[index].skills }
        return state
    }

    /// Pass one: Antigravity CLI not found; Claude Code, Codex and OpenCode pinned; Cursor CLI tracked, not pinned.
    static let normal = state(five, found: ["claude", "codex", "opencode", "cursor"], pinned: ["claude", "codex", "opencode"])

    /// The mock's `agents-config`: seven found, Goose not tracked, five pinned in the mock's order.
    static let full: CoreAgentsState = {
        var state = Self.state(ten, found: ["claude", "codex", "antigravity", "cursor", "opencode", "copilot", "goose"],
                          pinned: ["claude", "codex", "antigravity", "cursor", "opencode"])
        if let goose = state.agents.firstIndex(where: { $0.id == "goose" }) { state.agents[goose].tracked = false }
        return state
    }()

    static let nonePinned = state(five, found: ["claude", "codex"], pinned: [])

    static let shots: [Shot] = [
        Shot(name: "normal-1440", agents: normal),
        Shot(name: "ten-illustration-1440", registry: ten, agents: full),
        Shot(name: "replace-ten-illustration", registry: ten, agents: full) { _, state in
            state.pressPin(state.model().row("copilot")!, in: state.model())
        },
        Shot(name: "untrack", agents: normal) { _, state in state.pressTrack(state.model().row("codex")!, in: state.model()) },
        Shot(name: "pinned-pill", registry: ten, agents: full) { _, state in state.filter = .pinned },
        Shot(name: "none-pinned", agents: nonePinned),
        Shot(name: "skills-none-pinned", page: .skills, agents: nonePinned),
        Shot(name: "normal-1000", width: 1000, agents: normal),
        Shot(name: "failed", failure: "~/.spacevibe/agents.json could not be read as SpaceVibe's list of tracked and pinned agents."),
        Shot(name: "skills-unreadable", page: .skills,
             failure: "~/.spacevibe/agents.json could not be read as SpaceVibe's list of tracked and pinned agents."),
    ]

    static func run(into directory: URL) throws {
        for shot in shots {
            for choice in [AppearanceChoice.dark, .light] {
                for look in ShotRenderer.frameLooks {
                    try write(shot, look: look, choice: choice, into: directory)
                }
            }
        }
    }

    private static func write(_ shot: Shot, look: MaterialLook, choice: AppearanceChoice, into directory: URL) throws {
        let core = EquipShotCore(.normal, kind: .skill, agentsRegistry: shot.registry, agents: shot.agents, agentsFailure: shot.failure)
        let toasts = ToastCenter(announce: false)
        let env = AppEnvironment(toasts: toasts, makeCoreClient: { core })
        let model = FrameModel(core: core, toasts: toasts, route: FrameRoute(page: shot.page))
        let state = AgentsScreenState.of(model)
        // `ImageRenderer` runs no `.task`: the store is started here and the run loop spun until `clis.state` and the rows answered.
        var ready = false
        Task { @MainActor in
            Task { await model.store.start() }
            for _ in 0..<500 {
                let answered = { (source: FrameSource) in model.store.states[source].map { $0 != .loading } ?? false }
                if answered(.agents), answered(.loadout) { break }
                try? await Task.sleep(for: .milliseconds(10))
            }
            shot.prepare(model, state)
            ready = true
        }
        try ShotHarness.wait("the Agents shot \(shot.name)") { ready }
        let view = AppFrame(model: model, look: look, sidebarValues: .from(model.store))
            .spaceVibeRoot(shell: ShellModel(tabs: DemoTabs.make(), appearance: AppearanceStore(forced: choice)), toasts: toasts, env: env)
            .frame(width: shot.width, height: ShotRenderer.size.height)
        try ShotRenderer.write(view, name: "frame-agents-\(shot.name)-\(look)", choice: choice, to: directory)
    }
}
