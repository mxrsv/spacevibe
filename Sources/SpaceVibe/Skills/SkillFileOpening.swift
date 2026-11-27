import AppKit
import Foundation

/// What the panel's "Open SKILL.md" does with a skill's file (RS-T6, SP-R14), with the guard the shipped Skills page has had
/// since H3 (`SkillsModel.openFile`): macOS picks the app from the link's target, so a `SKILL.md` linked to a `.command` would
/// run in Terminal. Only a resolved regular `.md` file opens; anything else (a link to another kind of file, a folder, a
/// missing file) is shown in Finder instead. Pure up to the file system's answer, so the tests drive it with temporary folders
/// (S-R1).
enum SkillFileOpening {
    enum Action: Equatable {
        case open(URL)
        case reveal(URL)
    }

    /// What to do with `path`, the file the core names for the skill.
    static func action(forFile path: String) -> Action {
        let resolved = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        let isRegular = (try? resolved.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true
        return isRegular && resolved.pathExtension.lowercased() == "md" ? .open(resolved) : .reveal(resolved)
    }

    /// Opens the file in its default app, or shows it in Finder (`action(forFile:)`).
    @MainActor
    static func perform(file path: String) {
        switch action(forFile: path) {
        case .open(let url): NSWorkspace.shared.open(url)
        case .reveal(let url): NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    /// "Show in Finder": the skill's folder selected in a Finder window.
    @MainActor
    static func reveal(folder path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }
}
