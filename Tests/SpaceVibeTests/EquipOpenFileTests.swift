import Foundation
import Testing
@testable import SpaceVibe

@Suite("Open SKILL.md hands over only a plain-text document (S-R4)")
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
}
