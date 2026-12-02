import Foundation
import Testing
@testable import SpaceVibe

/// The Skills page's multi-removal against the real Go core, on a private copy of the fixture home (S-R1; nothing under
/// `core/testdata` is edited, B6, S-R2): the members the page would send for ticked rows go through `loadout.removeMany` as the
/// page makes the call, and the folders, the journal and Undo are checked on disk. The page's own pure model supplies the rows,
/// the ticks and the members (`SkillsSelectModel`, `EquipSheet.removal`), so a mismatch between what the page assumes and what the
/// core does shows here, not in the fake core's tests. Extra state (a link to a skill) is built inside the copy.
@Suite("CoreClient, removing skills as the Skills page does")
struct CoreClientSkillRemovalTests {
    /// The page's view of the real core: the ranked rows, and the members it would send for some rows.
    struct Page {
        let rows: CoreLoadoutRows
        let registry: [CoreRegistryCLI]
        let list: EquipListModel
        let ranked: SkillsRankedModel

        init(_ client: CoreClient) async throws {
            // As the app does: the first usage scan, then `loadout.rows` with its counts (a skill is not ticked while it counts).
            _ = try await client.usageScan(progress: nil)
            rows = try await client.loadoutRows()
            registry = try await client.clisRegistry().clis
            let now = Date()
            let world = FrameWorld(snapshot: FrameTestData.snapshot(rows, registry: registry), now: now)
            list = EquipListModel.make(kind: .skills, world: world, loading: [], failed: [], failure: nil, view: EquipViewState(), now: now)
            ranked = SkillsRankedModel.make(from: list, kept: [])
        }

        func row(_ name: String) throws -> SkillsRankedRow { try #require(ranked.rows.first { $0.name == name }, "no row \(name)") }

        /// What `EquipPageState.removeEverywhere` sends: the sheet's removal with every installed agent ticked.
        func members(_ names: [String]) throws -> [String] {
            let sheet = EquipSheetState(mode: .remove, rowIDs: try names.map { try row($0).id }, ticked: Set(registry.map(\.id)))
            return try #require(EquipSheet.removal(sheet, rows: list.all)?.members)
        }

        func review(_ names: [String]) throws -> SkillsSelectModel {
            SkillsSelectModel.make(ranked, ticked: Set(try names.map { try row($0).id }), registry: registry)
        }

        func path(of member: String) throws -> String { try #require((rows.items + rows.extraItems).first { $0.id == member }?.path) }
    }

    private func withFixture<T>(prepare: (CoreFixtureHome) throws -> Void = { _ in }, _ body: (CoreFixtureHome, CoreClient) async throws -> T) async throws -> T {
        let fixture = try await CoreFixtureHome.make()
        try prepare(fixture)
        let client = try fixture.client()
        defer {
            client.shutdown()
            fixture.remove()
        }
        return try await body(fixture, client)
    }

    /// Whether something, a link included, is at `path` (lstat: a dangling link counts).
    private func exists(_ path: String) -> Bool { (try? FileManager.default.attributesOfItem(atPath: path)) != nil }

    /// Every symbolic link under the home and where it points, outside the data folder.
    private func links(_ fixture: CoreFixtureHome) throws -> [String: String] {
        var out: [String: String] = [:]
        for relative in try FileManager.default.subpathsOfDirectory(atPath: fixture.home.path) where !relative.hasPrefix(".spacevibe") {
            let path = fixture.home.appendingPathComponent(relative).path
            if let target = try? FileManager.default.destinationOfSymbolicLink(atPath: path) { out[relative] = target }
        }
        return out
    }

    private func journalCount(_ client: CoreClient) async throws -> Int { try await client.journalHistory().entries.count }

    @Test("two ticked skills: the page's members remove both skills' folders as one journal entry, and one Undo puts them back byte for byte", .timeLimit(.minutes(1)))
    func removeTwoAndUndo() async throws {
        try await withFixture { fixture, client in
            let page = try await Page(client)
            // tdd is Claude Code's alone; explain has a folder in Claude Code's and one in Codex's.
            let ids = try page.members(["tdd", "explain"])
            #expect(ids.count == 3, "one folder of tdd and two of explain: \(ids)")
            let review = try page.review(["tdd", "explain"])
            #expect(review.entries.map(\.name).sorted() == ["explain", "tdd"] && review.folderTotal == 3 && review.otherSkills == 0)
            let folders = try ids.map { try page.path(of: $0) }
            #expect(folders.allSatisfy(exists), "every folder is there before")
            let before = try await fixture.tree()
            let journal = try await journalCount(client)

            let result = try await client.loadoutRemoveMany(ids: ids)
            #expect(folders.allSatisfy { !exists($0) }, "every folder of both skills is gone from the agents' folders")
            #expect(try await journalCount(client) == journal + 1, "one journal entry, not one per skill")
            #expect(Set(result.lost) == ["claude", "codex"] && result.entry.count >= 3)
            let removed = try await fixture.tree()
            #expect(Set(removed.difference(from: before)) == Set(before.keys.filter { $0.contains("/skills/tdd/") || $0.contains("/skills/explain/") }),
                    "exactly the files of the two skills changed")
            let after = try await Page(client)
            #expect(after.ranked.rows.first { $0.name == "tdd" } == nil && after.ranked.rows.first { $0.name == "explain" } == nil)
            #expect(after.ranked.counts.installed == page.ranked.counts.installed - 2, "the page counts again")

            _ = try await client.journalUndo(id: result.entry.id)
            #expect(folders.allSatisfy(exists))
            #expect(try await fixture.tree().difference(from: before).isEmpty, "every file is back with the same bytes")
            let restored = try await Page(client)
            #expect(restored.ranked.counts == page.ranked.counts && restored.ranked.rows.map(\.id) == page.ranked.rows.map(\.id))
        }
    }

    @Test("a skill another one links to: the page names the link, sends it too and the core accepts; the folder alone is refused", .timeLimit(.minutes(1)))
    func linkGoesWithTheFolder() async throws {
        try await withFixture(prepare: { fixture in
            // A second name for Claude Code's tdd skill, in the same skills folder. A link shares its SKILL.md, so it is a row of its
            // own only when that file names no skill (the folder's name is then the skill's): the copy's tdd loses its `name:` line.
            try "---\ndescription: Test-driven development\n---\n\nSynthetic skill for screenshots.\n"
                .write(to: fixture.home.appendingPathComponent(".claude/skills/tdd/SKILL.md"), atomically: true, encoding: .utf8)
            try FileManager.default.createSymbolicLink(atPath: fixture.home.appendingPathComponent(".claude/skills/tdd-alias").path,
                                                       withDestinationPath: fixture.home.appendingPathComponent(".claude/skills/tdd").path)
        }) { fixture, client in
            let page = try await Page(client)
            let review = try page.review(["tdd"])
            #expect(review.entries.map(\.alsoRemoves) == [["tdd-alias"]] && review.entries.first?.also == "Also removes tdd-alias")
            #expect(review.otherSkills == 1 && review.removeTitle == "Remove 2 skills")
            let ids = try page.members(["tdd"])
            #expect(ids.count == 2 && ids.contains { $0.hasSuffix(":tdd-alias") }, "\(ids)")
            let before = try await fixture.tree()
            let linksBefore = try links(fixture)

            // What an older page sent: the folder alone. The core requires the link to be named.
            let refused = try await #require(throws: CoreError.self) { try await client.loadoutRemoveMany(ids: ids.filter { !$0.hasSuffix(":tdd-alias") }) }
            #expect(refused.status == 409)
            #expect(try await fixture.tree().difference(from: before).isEmpty && (try links(fixture)) == linksBefore, "a refusal changes nothing")

            let result = try await client.loadoutRemoveMany(ids: ids)
            let home = fixture.home.path
            #expect(!exists("\(home)/.claude/skills/tdd") && !exists("\(home)/.claude/skills/tdd-alias"), "the folder and the link are both gone")
            _ = try await client.journalUndo(id: result.entry.id)
            #expect(try await fixture.tree().difference(from: before).isEmpty && (try links(fixture)) == linksBefore)
        }
    }

    @Test("a skill in ~/.gemini/config/skills: the readers map names the Antigravity app and IDE, the review and the sheet name them, and the core removes it only when the write passes them", .timeLimit(.minutes(1)))
    func antigravityAppFolder() async throws {
        let app = "the Antigravity app and IDE"
        try await withFixture(prepare: { fixture in
            // Antigravity CLI found, and one skill (a synthetic name no other folder holds) only in the folder it shares with the app and IDE.
            let skill = fixture.home.appendingPathComponent(".gemini/config/skills/sv-app-shared")
            try FileManager.default.createDirectory(at: fixture.home.appendingPathComponent(".gemini/antigravity-cli"), withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: skill, withIntermediateDirectories: true)
            try "---\nname: sv-app-shared\ndescription: Design, critique and polish a frontend interface\n---\n\nSynthetic skill.\n"
                .write(to: skill.appendingPathComponent("SKILL.md"), atomically: true, encoding: .utf8)
        }) { fixture, client in
            let page = try await Page(client)
            let folder = fixture.home.appendingPathComponent(".gemini/config/skills").path
            #expect(page.rows.folders.first { $0.path == folder }?.alsoReadBy == app)
            #expect(page.rows.folders.filter { $0.alsoReadBy != nil }.map(\.path) == [folder], "no other folder names anyone")

            let review = try page.review(["sv-app-shared"])
            #expect(review.note == "1 folder will be removed. Every agent that reads it loses the skill, and so do the Antigravity app and IDE. "
                + "Undo brings it back.")
            let row = try page.row("sv-app-shared")
            let sheet = EquipSheetState(mode: .remove, rowIDs: [row.id], ticked: ["antigravity"])
            let model = EquipSheet.model(sheet, rows: page.list.all, kind: .skills, clis: page.list.clis)
            #expect(model.lines.first { $0.id == "antigravity" }?.detail.hasSuffix(" · also read by the Antigravity app and IDE") == true)
            #expect(model.sharedWarning == "Shared files: this also removes it for the Antigravity app and IDE.")
            let removal = try #require(EquipSheet.removal(sheet, rows: page.list.all))
            #expect(removal.alsoReadBy == [app] && removal.members.count == 1)

            let before = try await fixture.tree()
            let journal = try await journalCount(client)
            // A write that did not name them (an older page): refused, nothing changes.
            let refused = try await #require(throws: CoreError.self) { try await client.loadoutRemoveMany(ids: removal.members) }
            #expect(refused.status == 409 && refused.message.contains("which the Antigravity app and IDE read too"))
            #expect(try await fixture.tree().difference(from: before).isEmpty, "a refusal changes nothing")
            #expect(try await journalCount(client) == journal)

            // The sheet's write, as the page runs it: it passes who the sheet named, and its toast names them.
            let write = FrameWrite.removeMembers(removal.rows, members: removal.members, alsoReadBy: removal.alsoReadBy,
                                                 registry: page.registry, control: "test")
            let outcome = try await write.run(client)
            guard case .entryToast(let entry, let label) = outcome else {
                Issue.record("outcome \(outcome)")
                return
            }
            #expect(label == "Removed sv-app-shared from Antigravity CLI and the Antigravity app and IDE")
            #expect(entry.label == "Removed skill sv-app-shared from Antigravity CLI and the Antigravity app and IDE" && entry.count == 1)
            #expect(!exists("\(folder)/sv-app-shared"))
            #expect(try await journalCount(client) == journal + 1, "one journal entry")

            _ = try await client.journalUndo(id: entry.id)
            #expect(try await fixture.tree().difference(from: before).isEmpty, "Undo puts the skill back byte for byte")
        }
    }

    @Test("a plugin's skill and a project's are refused by the core, and the page does not offer them", .timeLimit(.minutes(1)))
    func lockedSkillsAreRefused() async throws {
        try await withFixture { fixture, client in
            let page = try await Page(client)
            let before = try await fixture.tree()
            for (name, tick) in [("neon-postgres", SkillsSelectModel.Tick.plugin), ("bench-checklist", .project)] {
                let row = try page.row(name)
                #expect(SkillsSelectModel.tick(row) == tick, "the page leaves \(name) unticked")
                let refused = try await #require(throws: CoreError.self) { try await client.loadoutRemoveMany(ids: row.item.row.memberIDs) }
                #expect(refused.status == 403, "\(name): \(refused.message)")
            }
            #expect(try await fixture.tree().difference(from: before).isEmpty)
            #expect(try await journalCount(client) == 0)
        }
    }

    @Test("a project's link to a user skill: the core refuses the whole call, and the page does not let the skill be ticked", .timeLimit(.minutes(1)))
    func projectLinkRefusesTheCall() async throws {
        try await withFixture(prepare: { fixture in
            // The fixture's project, with a link in its skills folder to the user's own tdd skill.
            try FileManager.default.createSymbolicLink(atPath: fixture.home.appendingPathComponent("work/spacevibe-bench/.claude/skills/tdd-link").path,
                                                       withDestinationPath: fixture.home.appendingPathComponent(".claude/skills/tdd").path)
        }) { fixture, client in
            let page = try await Page(client)
            let tdd = try page.row("tdd")
            #expect(SkillsSelectModel.tick(tdd) == .projectLink, "the page's rule sees the project's link")
            let model = try SkillPanelModel.make(page.row("tdd"), kept: [], now: Date())
            #expect(model.removeBlock == SkillsSelectModel.Tick.projectLink.help)
            // Were it sent anyway, with every member the page would name, the core refuses it and nothing changes.
            let ids = try page.members(["tdd"])
            #expect(ids.contains { $0.contains("tdd-link") }, "the link is one of the members the page names: \(ids)")
            let before = try await fixture.tree()
            let linksBefore = try links(fixture)
            let refused = try await #require(throws: CoreError.self) { try await client.loadoutRemoveMany(ids: ids) }
            #expect(refused.status == 403, "\(refused.message)")
            #expect(try await fixture.tree().difference(from: before).isEmpty && (try links(fixture)) == linksBefore)
            #expect(try await journalCount(client) == 0)
            // The review leaves it out, and no call would be made for it.
            #expect(try page.review(["tdd"]).entries.isEmpty)
        }
    }

    @Test("a link with the same skill name is one row: its folder is counted in the row and named by nobody else", .timeLimit(.minutes(1)))
    func sameNameLinkIsOneRow() async throws {
        try await withFixture(prepare: { fixture in
            try FileManager.default.createSymbolicLink(atPath: fixture.home.appendingPathComponent(".claude/skills/tdd-alias").path,
                                                       withDestinationPath: fixture.home.appendingPathComponent(".claude/skills/tdd").path)
        }) { fixture, client in
            let page = try await Page(client)
            let review = try page.review(["tdd"])
            #expect(review.entries.first?.alsoRemoves == [] && review.entries.first?.folders == 2 && review.otherSkills == 0)
            let ids = try page.members(["tdd"])
            #expect(ids.count == 2 && ids.contains { $0.hasSuffix(":tdd-alias") })
            let before = try await fixture.tree()
            let result = try await client.loadoutRemoveMany(ids: ids)
            _ = try await client.journalUndo(id: result.entry.id)
            #expect(try await fixture.tree().difference(from: before).isEmpty)
        }
    }
}
