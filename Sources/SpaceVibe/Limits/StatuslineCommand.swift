import Foundation

/// The status-line capture's command lines (RD24, S-R4): the app puts one on the clipboard and never runs it.
enum StatuslineCommand {
    /// `'<helper>' statusline <subcommand>`: the path is one POSIX shell word, so a bundle in a folder with a space or a quote
    /// pastes as written.
    static func capture(helper: URL, subcommand: String) -> String {
        "'" + helper.path.replacingOccurrences(of: "'", with: "'\\''") + "' statusline " + subcommand
    }
}
