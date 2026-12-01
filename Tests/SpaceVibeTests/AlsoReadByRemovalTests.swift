import Foundation
import Testing
@testable import SpaceVibe

/// A folder that someone SpaceVibe does not know also reads (the readers map's `alsoReadBy`: the Antigravity app and IDE read
/// `~/.gemini/config/skills`). Every surface that can remove a skill from it names them before the press, and passes them to
/// `loadout.removeMany`, which refuses the folder otherwise: the per-agent sheet, the Skills review, Inbox's and Clean's
/// confirmation. A logo or tile never removes from it with one press. Built from the synthetic Skills data (`EquipShotData`) at
/// seven agents, where Antigravity CLI's folder holds commit-helper and stands in for `~/.gemini/config/skills`.
@Suite("Removal from a folder the Antigravity app and IDE read")
struct AlsoReadByRemovalTests {
    typealias D = EquipShotData
    static let app = "the Antigravity app and IDE"
    static let clis = 7

    /// The Skills data with Antigravity CLI's folder read by the app and IDE too.
    static func loadout() -> CoreLoadoutRows {
        var rows = D.loadout(.skill, specs: D.skills, registry: D.registry(count: clis), now: EquipListModelTests.now)
        rows.folders = rows.folders.map { folder in
            var folder = folder
            if folder.ownedBy == "antigravity" { folder.alsoReadBy = app }
            return folder
        }
        return rows
    }

    static func list() -> EquipListModel { EquipListModelTests.model(.skills, clis: clis, loadout: .some(loadout())) }

    static func world() -> FrameWorld {
        FrameWorld(snapshot: FrameTestData.snapshot(loadout(), registry: D.registry(count: clis)), now: EquipListModelTests.now)
    }

    static func row(_ name: String, in world: FrameWorld) throws -> FrameRow {
        try #require(world.rows.first { $0.kind == .skill && $0.name == name }, "no row \(name)")
    }

    @Test("the per-agent sheet names the app and IDE on Antigravity CLI's line, and in the warning once that line is ticked")
    func sheetNamesThem() throws {
        let list = Self.list()
        var sheet = EquipSheetState(mode: .remove, rowIDs: ["skill::commit-helper"])
        func model() -> PerCLISheetModel { EquipSheet.model(sheet, rows: list.all, kind: .skills, clis: list.clis) }

        let line = try #require(model().lines.first { $0.id == "antigravity" })
        #expect(line.otherReaders == [Self.app] && line.detail == "~/.gemini/skills · also read by the Antigravity app and IDE")
        #expect(model().lines.filter { $0.id != "antigravity" }.allSatisfy { !$0.detail.contains("Antigravity app") })
        #expect(model().sharedWarning == nil, "nothing ticked: nobody is named as losing it yet")

        sheet.ticked = ["antigravity"]
        #expect(model().sharedWarning == "Shared files: this also removes it for the Antigravity app and IDE.")
        let removal = try #require(EquipSheet.removal(sheet, rows: list.all))
        #expect(removal.members == ["antigravity:skill:commit-helper"] && removal.alsoReadBy == [Self.app],
                "the write passes exactly who the sheet named")

        // Claude Code's line takes nothing from that folder: the app and IDE are not named and not passed.
        sheet.ticked = ["claude"]
        #expect(!(model().sharedWarning ?? "").contains("Antigravity app"))
        #expect(try #require(EquipSheet.removal(sheet, rows: list.all)).alsoReadBy.isEmpty)
    }

    @Test("the Skills review names the app and IDE in its note for such a skill, and not for another")
    func reviewNamesThem() {
        let ranked = SkillsRankedModel.make(from: Self.list(), kept: [])
        let registry = D.registry(count: Self.clis)
        let review = SkillsSelectModel.make(ranked, ticked: ["skill::commit-helper"], registry: registry)
        #expect(review.alsoReadBy == [Self.app])
        #expect(review.note == "3 folders will be removed. Every agent that reads them loses the skill, and so do the Antigravity app "
            + "and IDE. Undo brings them back.")
        let other = SkillsSelectModel.make(ranked, ticked: ["skill::changelog-writer"], registry: registry)
        #expect(other.alsoReadBy.isEmpty && other.note == "1 folder will be removed. Every agent that reads it loses the skill. Undo brings it back.")
        // Both ticked: the app and IDE are named once.
        let both = SkillsSelectModel.make(ranked, ticked: ["skill::commit-helper", "skill::changelog-writer"], registry: registry)
        #expect(both.alsoReadBy == [Self.app] && (both.note ?? "").contains(", and so do the Antigravity app and IDE."))
    }

    @Test("Antigravity CLI's logo and tile are not a toggle for such a skill: Remove… names who loses it")
    func toggleHolds() throws {
        let list = Self.list()
        let row = try #require(list.all.first { $0.name == "commit-helper" })
        let antigravity = try #require(EquipListModelTests.toggle(row, "antigravity"))
        #expect(antigravity.hold == .alsoReadBy([Self.app]) && !antigravity.isToggle && antigravity.showsCheck && antigravity.badge == nil)
        #expect(antigravity.tooltip == "Antigravity CLI: On, sessions Unmeasurable (no log), also read by the Antigravity app and IDE; remove it with Remove…")
        #expect(EquipToggles.intent(antigravity, row: row.row, readers: row.readers) == .none)
        // Claude Code's logo takes nothing from that folder and stays a toggle.
        let claude = try #require(EquipListModelTests.toggle(row, "claude"))
        #expect(claude.hold == .none && claude.isToggle)
    }

    @Test("Inbox and Clean ask first for such a skill and name the app and IDE after the agents; another skill does not name them")
    func confirmationNamesThem() throws {
        let world = Self.world()
        let wording = InboxWording(world: world, now: EquipListModelTests.now)
        let commit = try Self.row("commit-helper", in: world)
        #expect(RowRemoval.alsoReadBy([commit], in: world) == [Self.app])
        #expect(wording.asksBeforeRemoving(commit) && wording.loserNames(commit).last == Self.app)
        #expect(RemoveConfirmation.fromLine(wording.loserNames(commit)).hasSuffix(" and the Antigravity app and IDE"))
        let changelog = try Self.row("changelog-writer", in: world)
        #expect(RowRemoval.alsoReadBy([changelog], in: world).isEmpty && !wording.loserNames(changelog).contains(Self.app))
        #expect(RowRemoval.alsoReadBy([commit, changelog], in: world) == [Self.app])
    }

    @Test("the toast of a removal the core answered with alsoLost names them after the agents")
    func toastNamesThem() {
        let entry = CoreJournalEntry(id: "e", at: "2026-12-01T00:00:00.000Z", label: "", undone: false, count: 1)
        let result = CoreRemoveManyResult(entry: entry, lost: ["antigravity"], alsoLost: [Self.app])
        #expect(result.losers == ["antigravity", Self.app])
        let registry = D.registry(count: Self.clis)
        #expect(FrameWrite.removedMembers("commit-helper", lost: result.losers, registry: registry, shared: false, copiedTo: [])
            == "Removed commit-helper from Antigravity CLI and the Antigravity app and IDE")
        #expect(CoreRemoveManyResult(entry: entry, lost: ["claude"]).losers == ["claude"])
    }
}
