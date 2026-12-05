import SwiftUI

/// The Agents shots (`SPACEVIBE_SHOT_SCREEN=agents`) from the synthetic registry and readers map of `InboxSynthetic` (S-R2),
/// in both looks, dark only (PT4). Files are `frame-agents-config[-<state>]-1440-<look>-dark.png`, named to pair with the dark
/// mock's `out/agents-config.png`:
///
/// - `frame-agents-config`: the two agents the core reads, both found, tracked and pinned (Balance's default pins);
/// - with no mock pair: `reading` (the registry has not answered), `failed` (it could not be read), `many` (ten agents of
///   which only Claude Code and Codex have folders on this Mac, Codex hidden, three pinned: the worst case the table takes).
@MainActor
enum AgentsShots {
    struct Shot {
        let name: String
        var clis = 2
        var registryState: FrameSourceState? = .ready
        var hidden: Set<String> = []
        var pins: [String]?
        var size: CGSize = ShotRenderer.size
    }

    static let shots: [Shot] = [
        Shot(name: ""),
        Shot(name: "reading", clis: 0, registryState: .loading),
        Shot(name: "failed", clis: 0, registryState: .failed("The core stopped before it answered. SpaceVibe starts it again on the next refresh.")),
        Shot(name: "many", clis: 10, hidden: ["codex"], pins: ["claude", "codex", "cursor"]),
        // No mock pair: the compact window (`system.md` section 6; the pins panel has no sheet, mock S96).
        Shot(name: "compact", size: ShotRenderer.compactSize),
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
        let world = InboxSynthetic.world(.normal, clis: max(shot.clis, 2))
        let registry = shot.clis == 0 ? [] : world.snapshot.registry
        let preferences = CLIPreferences(defaults: nil, hidden: shot.hidden, pins: shot.pins)
        var facts = world.facts
        facts.hidden = preferences.hidden(in: registry)
        let shown = FrameWorld(snapshot: world.snapshot, facts: facts, now: InboxSynthetic.now)
        let loading: Set<FrameSource> = shot.registryState == .loading ? [.registry] : []
        let failed: Set<FrameSource> = if case .failed = shot.registryState { [.registry] } else { [] }
        let inputs = AgentsInputs(registry: registry, registryState: shot.registryState,
                                  folders: shot.clis == 0 ? nil : world.snapshot.loadout?.folders,
                                  foldersState: shot.clis == 0 ? .loading : .ready,
                                  trackedFigure: shown.figure(for: .agents, loading: loading, failed: failed))
        var sidebar = InboxShots.sidebar(shown)
        sidebar.values[.agents] = FrameSidebarValue(figure: inputs.trackedFigure, page: .agents)
        let env = AppEnvironment.shared
        let model = FrameModel(core: env.goCore, toasts: env.toasts, route: FrameRoute(page: .agents))
        let view = AppFrame(model: model, look: look, sidebarValues: sidebar, windowSize: shot.size) { page, model in
            page == .agents ? .agents(model: model, fixed: inputs, preferences: preferences) : .notBuilt(page)
        }
        .spaceVibeRoot(appearance: AppearanceStore(forced: choice), toasts: ToastCenter(announce: false), env: env)
        .frame(width: shot.size.width, height: shot.size.height)
        let name = shot.name.isEmpty ? "frame-agents-config" : "frame-agents-config-\(shot.name)"
        try ShotRenderer.write(view, name: "\(name)-\(Int(shot.size.width))-\(look)", choice: choice, to: directory)
    }
}
