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
}
