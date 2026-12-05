import Foundation
import Testing
@testable import SpaceVibe

@Suite("Open SKILL.md hands over only a Markdown document (S-R4)")
struct EquipOpenFileTests {
    @Test("a Markdown file opens; an executable, a folder, a missing file or a link to a script does not")
    func openable() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("equip-open-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let md = dir.appendingPathComponent("SKILL.md")
        try "# skill\n".write(to: md, atomically: true, encoding: .utf8)
        #expect(EquipPanelFacts.isOpenableDocument(md))

        let script = dir.appendingPathComponent("run.md")
        try "#!/bin/sh\necho hi\n".write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        #expect(!EquipPanelFacts.isOpenableDocument(script))

        let link = dir.appendingPathComponent("LINK.md")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: script)
        #expect(!EquipPanelFacts.isOpenableDocument(link.resolvingSymlinksInPath()))

        #expect(!EquipPanelFacts.isOpenableDocument(dir))
        #expect(!EquipPanelFacts.isOpenableDocument(dir.appendingPathComponent("missing.md")))
    }

    @Test("the real file behind a SKILL.md link must be Markdown: a link to a non-executable script is refused, one to a .md opens")
    func linkTarget() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("equip-open-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        // A script the shell or Python would run, not executable, so only its type tells it apart from a document.
        let script = dir.appendingPathComponent("x.py")
        try "print('hi')\n".write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: script.path)
        let toScript = dir.appendingPathComponent("script-skill").appendingPathComponent("SKILL.md")
        try FileManager.default.createDirectory(at: toScript.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: toScript, withDestinationURL: script)
        #expect(!EquipPanelFacts.isOpenableDocument(toScript.resolvingSymlinksInPath()))

        for name in ["run.sh", "notes.txt"] {
            let other = dir.appendingPathComponent(name)
            try "echo hi\n".write(to: other, atomically: true, encoding: .utf8)
            #expect(!EquipPanelFacts.isOpenableDocument(other), "\(name) is plain text, not Markdown")
        }

        let plain = dir.appendingPathComponent("plain-skill").appendingPathComponent("SKILL.md")
        try FileManager.default.createDirectory(at: plain.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "# skill\n".write(to: plain, atomically: true, encoding: .utf8)
        #expect(EquipPanelFacts.isOpenableDocument(plain.resolvingSymlinksInPath()))

        let real = dir.appendingPathComponent("shared.md")
        try "# shared\n".write(to: real, atomically: true, encoding: .utf8)
        let toMarkdown = dir.appendingPathComponent("linked-skill").appendingPathComponent("SKILL.md")
        try FileManager.default.createDirectory(at: toMarkdown.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: toMarkdown, withDestinationURL: real)
        #expect(EquipPanelFacts.isOpenableDocument(toMarkdown.resolvingSymlinksInPath()))
    }
}
