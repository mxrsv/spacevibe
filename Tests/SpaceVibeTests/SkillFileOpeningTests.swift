import Foundation
import Testing
@testable import SpaceVibe

/// RS-T6, SP-R14: the panel's `Open SKILL.md` keeps the guard of the shipped Skills page (H3, `SkillsOpenFileTests`): a link's
/// target is never handed to the system. A `SKILL.md` that links to a `.command` would run in Terminal, so only a resolved
/// regular `.md` file opens and anything else is shown in Finder. Temp folders only (S-R1).
@Suite("Skills panel, Open SKILL.md")
struct SkillFileOpeningTests {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("sv-panel-open-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test("a plain SKILL.md opens")
    func plainFileOpens() throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("SKILL.md")
        try "# demo\n".write(to: file, atomically: true, encoding: .utf8)
        #expect(SkillFileOpening.action(forFile: file.path) == .open(file.resolvingSymlinksInPath()))
    }

    @Test("a SKILL.md linked to a .md opens the resolved file")
    func linkToMarkdownOpens() throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let target = dir.appendingPathComponent("plain.md")
        try "# demo\n".write(to: target, atomically: true, encoding: .utf8)
        let link = dir.appendingPathComponent("SKILL.md")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
        #expect(SkillFileOpening.action(forFile: link.path) == .open(target.resolvingSymlinksInPath()))
    }

    @Test("a SKILL.md linked to a .command is shown in Finder, never opened")
    func linkToCommandReveals() throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let target = dir.appendingPathComponent("run.command")
        try "#!/bin/sh\necho hi\n".write(to: target, atomically: true, encoding: .utf8)
        let link = dir.appendingPathComponent("SKILL.md")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
        #expect(SkillFileOpening.action(forFile: link.path) == .reveal(target.resolvingSymlinksInPath()))
    }

    @Test("a missing file, a folder and a regular file that is not markdown are shown in Finder")
    func notAMarkdownFileReveals() throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let missing = dir.appendingPathComponent("SKILL.md")
        #expect(SkillFileOpening.action(forFile: missing.path) == .reveal(missing.resolvingSymlinksInPath()))
        #expect(SkillFileOpening.action(forFile: dir.path) == .reveal(dir.resolvingSymlinksInPath()))
        let script = dir.appendingPathComponent("SKILL.sh")
        try "echo hi\n".write(to: script, atomically: true, encoding: .utf8)
        #expect(SkillFileOpening.action(forFile: script.path) == .reveal(script.resolvingSymlinksInPath()))
    }

    @Test("a SKILL.md linked to a .md outside the skill's folder is shown in Finder, never opened")
    func linkOutsideReveals() throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let skill = dir.appendingPathComponent("skills/demo")
        let elsewhere = dir.appendingPathComponent("notes")
        try FileManager.default.createDirectory(at: skill, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        let target = elsewhere.appendingPathComponent("secret.md")
        try "# not the skill\n".write(to: target, atomically: true, encoding: .utf8)
        let link = skill.appendingPathComponent("SKILL.md")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
        #expect(SkillFileOpening.action(forFile: link.path) == .reveal(target.resolvingSymlinksInPath()))
        #expect(SkillFileOpening.action(forFile: link.path, folder: skill.path) == .reveal(target.resolvingSymlinksInPath()))
        // A folder name that only starts like the skill's is not inside it.
        let sibling = dir.appendingPathComponent("skills/demo-two")
        try FileManager.default.createDirectory(at: sibling, withIntermediateDirectories: true)
        let near = sibling.appendingPathComponent("SKILL.md")
        try "# near\n".write(to: near, atomically: true, encoding: .utf8)
        #expect(SkillFileOpening.action(forFile: near.path, folder: skill.path) == .reveal(near.resolvingSymlinksInPath()))
    }

    @Test("a SKILL.md linked to a .md inside the skill's folder opens, and a skill folder that is itself a link opens its own file")
    func linkInsideOpens() throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let skill = dir.appendingPathComponent("skills/demo")
        let docs = skill.appendingPathComponent("docs")
        try FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
        let target = docs.appendingPathComponent("real.md")
        try "# demo\n".write(to: target, atomically: true, encoding: .utf8)
        let link = skill.appendingPathComponent("SKILL.md")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
        #expect(SkillFileOpening.action(forFile: link.path, folder: skill.path) == .open(target.resolvingSymlinksInPath()))
        // The agent's folder holds a link to the real skill folder: the file resolves inside the resolved folder.
        let alias = dir.appendingPathComponent("agent/skills/demo")
        try FileManager.default.createDirectory(at: alias.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: skill)
        let viaAlias = alias.appendingPathComponent("SKILL.md")
        #expect(SkillFileOpening.action(forFile: viaAlias.path, folder: alias.path) == .open(target.resolvingSymlinksInPath()))
        #expect(SkillFileOpening.action(forFile: viaAlias.path) == .open(target.resolvingSymlinksInPath()))
    }
}
