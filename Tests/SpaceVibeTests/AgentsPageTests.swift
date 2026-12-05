import Foundation
import Testing
@testable import SpaceVibe

/// The Agents page (PT-R4, mock D33): its rows, found, track and pin states from the registry, the readers map and Settings ›
/// CLIs, the filters, and the Tracked figure the sidebar shares (AR3). Writes go through `CLIPreferences` as Settings does.
@Suite("Agents page")
@MainActor
struct AgentsPageTests {
    private static func inputs(clis: Int = 2, registryState: FrameSourceState? = .ready, folders: Bool = true,
                               foldersState: FrameSourceState? = .ready, preferences: CLIPreferences) -> AgentsInputs {
        let registry = InboxSynthetic.registry(clis)
        var facts = FrameFacts()
        facts.hidden = preferences.hidden(in: registry)
        let world = FrameWorld(snapshot: FrameSnapshot(registry: registry), facts: facts, now: InboxSynthetic.now)
        let loading: Set<FrameSource> = registryState == .loading ? [.registry] : []
        return AgentsInputs(registry: registry, registryState: registryState, folders: folders ? InboxSynthetic.folders(registry) : nil,
                            foldersState: foldersState, trackedFigure: world.figure(for: .agents, loading: loading, failed: []))
    }

    private static func page(clis: Int = 2, folders: Bool = true, foldersState: FrameSourceState? = .ready,
                             preferences: CLIPreferences? = nil) -> AgentsPage {
        let preferences = preferences ?? CLIPreferences(defaults: nil)
        return AgentsPage(inputs(clis: clis, folders: folders, foldersState: foldersState, preferences: preferences), preferences: preferences)
    }

    private final class Toasts {
        var shown: [(String, ToastTone)] = []
    }

    private static func actions(_ preferences: CLIPreferences, clis: Int = 2, toasts: Toasts) -> AgentsActions {
        let registry = InboxSynthetic.registry(clis)
        return AgentsActions(preferences: preferences, registry: registry, folders: InboxSynthetic.folders(registry),
                             toast: { toasts.shown.append(($0, $1)) }, tryAgain: {})
    }

    @Test("one row per registry agent, in its order: own Skills folder, found, tracked, pinned 1 and 2 by default")
    func rows() {
        let page = Self.page()
        #expect(page.phase == .ready)
        #expect(page.rows.map(\.id) == ["claude", "codex"])
        #expect(page.rows.map(\.folder) == ["~/.claude/skills", "~/.codex/skills"])
        #expect(page.rows.allSatisfy { $0.found == .found && $0.isTracked && $0.canChangeTrack && $0.canBalance })
        #expect(page.rows.map(\.pinNumber) == [1, 2])
        #expect(page.pins.map(\.id) == ["claude", "codex"])
        #expect(page.foundCount == 2 && page.heroValue == "2" && page.heroUnit == "of 2")
        #expect(page.notFoundValue == "0" && page.pinsCount == "2 of 3")
    }

    @Test("found comes from the readers map: pending while it reads, Not known once it failed, never a guess")
    func foundStates() {
        let reading = Self.page(folders: false, foldersState: .loading)
        #expect(reading.rows.allSatisfy { $0.found == .reading })
        #expect(reading.heroValue == nil && reading.notFoundValue == nil && reading.count(.onMac) == nil)
        let failed = Self.page(folders: false, foldersState: .failed("unreadable"))
        #expect(failed.rows.allSatisfy { $0.found == .unknown })
        #expect(failed.heroValue == AgentsPage.unknownFigure && failed.count(.notFound) == nil)
        // The rest of the page does not wait for the map.
        #expect(failed.count(.tracked) == 2 && failed.count(.all) == 2)
    }

    @Test("an agent with no folder of its own is Not found, with an empty folder cell; filters count each state")
    func manyAgents() {
        let page = Self.page(clis: 10)
        #expect(page.total == 10 && page.foundCount == 2 && page.notFoundCount == 8)
        let cursor = page.rows.first { $0.id == "cursor" }
        #expect(cursor?.found == .notFound && cursor?.folder == nil)
        #expect(page.count(.all) == 10 && page.count(.onMac) == 2 && page.count(.notFound) == 8)
        #expect(page.count(.tracked) == 10 && page.count(.pinned) == 2)
        #expect(page.shown(.onMac, query: FrameSearchQuery("")).map(\.id) == ["claude", "codex"])
        #expect(page.shown(.all, query: FrameSearchQuery("qwen")).map(\.id) == ["qwen"])
        #expect(page.shown(.notFound, query: FrameSearchQuery("claude")).isEmpty)
        // Aider holds neither Skills nor Subagents: Balance cannot compare it, so it has no Pin.
        #expect(page.rows.first { $0.id == "aider" }?.canBalance == false)
    }

    @Test("pin states: three pinned leave every other Pin disabled, with the reason as its tooltip")
    func pinsFull() {
        let preferences = CLIPreferences(defaults: nil, pins: ["claude", "codex", "cursor"])
        let page = Self.page(clis: 10, preferences: preferences)
        #expect(page.pins.map(\.id) == ["claude", "codex", "cursor"] && page.pinsCount == "3 of 3")
        let copilot = page.rows.first { $0.id == "copilot" }!
        #expect(!copilot.isPinned && !copilot.canPin)
        #expect(copilot.pinHelp == "Three agents are pinned; unpin one to pin GitHub Copilot")
        #expect(page.rows.first { $0.id == "cursor" }?.pinNumber == 3)
    }

    @Test("track: the last tracked agent cannot be hidden; the press is refused with Settings' toast and nothing changes")
    func trackGuard() {
        let preferences = CLIPreferences(defaults: nil)
        let toasts = Toasts()
        let actions = Self.actions(preferences, toasts: toasts)
        actions.setTracked(Self.page(preferences: preferences).rows[1])
        let after = Self.page(preferences: preferences)
        #expect(after.rows.map(\.isTracked) == [true, false])
        #expect(after.rows[0].canChangeTrack == false, "the last one shown")
        #expect(after.trackedValue == "1" && after.count(.tracked) == 1)
        actions.setTracked(after.rows[0])
        #expect(Self.page(preferences: preferences).rows.map(\.isTracked) == [true, false])
        #expect(toasts.shown.count == 1 && toasts.shown[0].1 == .danger)
        #expect(toasts.shown[0].0 == SettingsCLIRow.refusal(.lastShown, name: "Claude Code"))
        // Hidden is not unpinned: the pins stay as Settings › CLIs keeps them.
        #expect(Self.page(preferences: preferences).pins.map(\.id) == ["claude", "codex"])
    }

    @Test("RD55 through the page: unpinning one of two turns Balance off, pinning one from none pins a partner, both said")
    func pinsRD55() {
        let preferences = CLIPreferences(defaults: nil)
        let toasts = Toasts()
        let actions = Self.actions(preferences, toasts: toasts)
        actions.setPinned(false, Self.page(preferences: preferences).rows[1])
        #expect(Self.page(preferences: preferences).pins.isEmpty)
        #expect(toasts.shown.last?.0 == "Balance needs two CLIs, so it is off." && toasts.shown.last?.1 == .info)
        actions.setPinned(true, Self.page(preferences: preferences).rows[1])
        #expect(Self.page(preferences: preferences).pins.map(\.id) == ["claude", "codex"])
        #expect(toasts.shown.last?.0 == "Pinned Claude Code too: Balance compares two CLIs.")
    }

    @Test("a third pin on ten agents, then a fourth is refused with the pins-full toast")
    func pinsThirdAndFourth() {
        let preferences = CLIPreferences(defaults: nil)
        let toasts = Toasts()
        let actions = Self.actions(preferences, clis: 10, toasts: toasts)
        let page = Self.page(clis: 10, preferences: preferences)
        actions.setPinned(true, page.rows.first { $0.id == "cursor" }!)
        #expect(Self.page(clis: 10, preferences: preferences).pins.map(\.id) == ["claude", "codex", "cursor"])
        #expect(toasts.shown.isEmpty)
        actions.setPinned(true, page.rows.first { $0.id == "copilot" }!)
        #expect(toasts.shown.last?.0 == SettingsCLIRow.refusal(.pinsFull, name: "GitHub Copilot"))
    }

    @Test("the Tracked tile and the sidebar read one figure: \"2 tracked\", pending while the registry reads")
    func heroEqualsSidebar() {
        let page = Self.page()
        #expect(page.trackedFigure == .count(2, tone: nil) && page.trackedValue == "2")
        let value = FrameSidebarValue(figure: page.trackedFigure, page: .agents)
        #expect(value.trailing == .count("2 tracked"))
        #expect(value.spokenLabel(for: .agents) == "Agents, 2 tracked")
        let preferences = CLIPreferences(defaults: nil, hidden: ["codex"])
        let hidden = Self.page(preferences: preferences)
        #expect(hidden.trackedValue == "1" && FrameSidebarValue(figure: hidden.trackedFigure, page: .agents).trailing == .count("1 tracked"))
        let world = FrameWorld(snapshot: FrameSnapshot(), now: InboxSynthetic.now)
        #expect(world.figure(for: .agents, loading: [.registry], failed: []) == .pending)
        #expect(world.figure(for: .agents, loading: [], failed: [.registry]) == .failed)
    }

    @Test("the registry's read: reading with nothing yet, failed with nothing read before")
    func registryPhases() {
        let preferences = CLIPreferences(defaults: nil)
        let empty = AgentsInputs(registry: [], registryState: .loading, folders: nil, foldersState: .loading, trackedFigure: .pending)
        let reading = AgentsPage(empty, preferences: preferences)
        #expect(reading.phase == .reading && reading.rows.isEmpty && reading.trackedValue == nil)
        var failedInputs = empty
        failedInputs.registryState = .failed("The core stopped.")
        #expect(AgentsPage(failedInputs, preferences: preferences).phase == .failed("The core stopped."))
    }

    @Test("Agents is the ninth page, alone in Setup, with the wide list: 680, 560 below 1360")
    func pageAndLayout() {
        #expect(FramePage.allCases.last == .agents && FramePage.SidebarGroup.setup.pages == [.agents])
        #expect(FramePage.agents.hasWideList && !FramePage.skills.hasWideList)
        #expect(FrameRoute.page(forShortcut: 9) == .agents)
        let wide = FrameRegionLayout.make(presentation: .docked, windowWidth: 1440, windowHeight: 900, isSidebarCollapsed: false, wideList: true)
        #expect(wide.listWidth == 680 && wide.panelWidth == 1136 - 680 - 16)
        let compact = FrameRegionLayout.make(presentation: .docked, windowWidth: 1280, windowHeight: 900, isSidebarCollapsed: false, wideList: true)
        #expect(compact.listWidth == 560)
    }
}
