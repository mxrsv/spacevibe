import Foundation
import Observation
import Testing
@testable import SpaceVibe

/// The store's one world per change (`FrameStore.stampedWorld`), the readings it does not store again, and the Equip page's one
/// list per world, view and search (`EquipPageState.list`).
@Suite("Frame store caches")
@MainActor
struct FrameStoreCacheTests {
    typealias D = FrameTestData

    private final class Flag: @unchecked Sendable { var raised = false }

    /// Two Skills, one Codex copy read through a link, so the rows have a readers map.
    private static func loadout() -> CoreLoadoutRows {
        var rows = D.loadout([
            D.item("pdf", cells: ["claude": D.sessions(3)], folder: "/h/.claude/skills/pdf", realPath: "/h/.claude/skills/pdf"),
            D.item("pdf", cli: .codex, owner: "link", cells: ["codex": D.sessions(1)], folder: "/h/.codex/skills/pdf",
                   realPath: "/h/.claude/skills/pdf"),
            D.item("lint", cells: ["claude": D.sessions(0)], folder: "/h/.claude/skills/lint", realPath: "/h/.claude/skills/lint"),
        ])
        rows.folders = [
            D.folder("/h/.claude/skills/pdf", readBy: ["claude"], ownedBy: "claude"),
            D.folder("/h/.codex/skills/pdf", readBy: ["codex"], ownedBy: "link", realPath: "/h/.claude/skills/pdf"),
            D.folder("/h/.claude/skills/lint", readBy: ["claude"], ownedBy: "claude"),
        ]
        return rows
    }

    private func started() async -> (FrameFakeCore, FrameModel) {
        let core = FrameFakeCore()
        core.loadout = Self.loadout()
        let model = FrameModel(core: core, toasts: ToastCenter(announce: false))
        await model.store.start()
        return (core, model)
    }

    private let t = Date(timeIntervalSince1970: 2_000_000_000)

    @Test("callers a moment apart share one world; an earlier clock or one past the reuse window builds its own")
    func worldPerClock() async {
        let (_, model) = await started()
        let store = model.store
        let builds = store.worldBuilds
        let first = store.stampedWorld(now: t)
        #expect(store.stampedWorld(now: t.addingTimeInterval(0.01)).stamp == first.stamp)
        #expect(store.world(now: t.addingTimeInterval(0.2)).rows.map(\.id) == first.world.rows.map(\.id))
        #expect(store.worldBuilds == builds + 1)
        #expect(store.stampedWorld(now: t.addingTimeInterval(-0.01)).stamp != first.stamp)
        #expect(store.stampedWorld(now: t.addingTimeInterval(FrameStore.worldReuse)).stamp != first.stamp)
        #expect(store.worldBuilds == builds + 3)
        store.stop()
    }

    @Test("a changed fact or reading builds a new world; an equal fact keeps it")
    func worldPerChange() async {
        let (core, model) = await started()
        let store = model.store
        let first = store.stampedWorld(now: t)
        store.facts.cleanLogAges["claude"] = 30
        let afterFact = store.stampedWorld(now: t)
        #expect(afterFact.stamp != first.stamp)
        #expect(afterFact.world.facts.cleanLogAges["claude"] == 30)
        store.facts.cleanLogAges["claude"] = 30
        #expect(store.stampedWorld(now: t).stamp == afterFact.stamp)
        var rows = Self.loadout()
        rows.items.removeLast()
        core.loadout = rows
        await store.reread([.loadout])
        let afterReading = store.stampedWorld(now: t)
        #expect(afterReading.stamp != afterFact.stamp)
        #expect(afterReading.world.rows(.skill).map(\.name) == ["pdf"])
        store.stop()
    }

    @Test("a reading equal to the one held is not stored again: no observer is told and the world stays")
    func equalReading() async {
        let (_, model) = await started()
        let store = model.store
        let stamp = store.stampedWorld(now: t).stamp
        let flag = Flag()
        withObservationTracking {
            _ = store.snapshot
            _ = store.states
            _ = store.facts
        } onChange: {
            flag.raised = true
        }
        await store.reread([.registry, .agents, .inventory, .loadout, .limits, .journal, .kept, .rules(.global)])
        #expect(!flag.raised)
        #expect(store.stampedWorld(now: t).stamp == stamp)
        store.stop()
    }

    @Test("the world's readers answer as the readers map built for that row alone")
    func readersFromIndex() async {
        let (_, model) = await started()
        let world = model.store.world(now: t)
        let loadout = Self.loadout()
        for row in world.rows {
            #expect(world.readers(of: row) == ItemReaders(row: row, folders: loadout.folders, loadoutItems: loadout.items + loadout.extraItems))
        }
        let pdf = world.rows.first { $0.name == "pdf" }
        #expect(world.readers(of: pdf!)?.members.map(\.readBy) == [["claude", "codex"], ["claude", "codex"]])
        model.store.stop()
    }

    @Test("the Equip list is built once per world, view and search, and equals a list built afresh")
    func listPerInputs() async {
        let (_, model) = await started()
        let state = EquipPageState.of(model, kind: .skills)
        func matchesFresh() -> Bool {
            let cached = state.list(now: t)
            let fresh = EquipListModel.from(model.store, kind: .skills, view: state.view, query: model.search.query, now: t)
            return cached.all.map(\.id) == fresh.all.map(\.id) && cached.visible.map(\.id) == fresh.visible.map(\.id)
                && cached.figure == fresh.figure && cached.phase == fresh.phase
        }
        #expect(matchesFresh())
        let builds = state.listBuilds
        _ = state.list(now: t.addingTimeInterval(0.01))
        #expect(state.listBuilds == builds)
        state.filter(.neverRan)
        #expect(matchesFresh())
        #expect(state.listBuilds == builds + 1)
        model.search.text = "lint"
        #expect(matchesFresh())
        #expect(state.listBuilds == builds + 2)
        model.store.facts.cleanLogAges["claude"] = 30
        #expect(matchesFresh())
        #expect(state.listBuilds == builds + 3)
        _ = state.list(now: t.addingTimeInterval(FrameStore.worldReuse))
        #expect(state.listBuilds == builds + 4, "a new world is a new list")
        model.store.stop()
    }
}
