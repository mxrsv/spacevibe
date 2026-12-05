import SwiftUI

/// What the Stop confirmation says for several sessions, and its title for one (RD-R16; `ActivityStopDialog`; GLOSSARY
/// "Stop": the one write with no Undo names the pid and the consequence first). Pure, so the wording and the cap are tested.
struct StopAlertText: Hashable, Sendable {
    struct Session: Hashable, Sendable {
        let title: String
        let pid: Int32
        /// The CLI's name, for the line.
        let cli: String
    }

    let sessions: [Session]

    /// `Stop “Fix flaky checkout test”?` for one, `Stop 3 sessions?` for several.
    var title: String {
        if sessions.count == 1 { return "Stop “\(sessions[0].title)”?" }
        return "Stop \(NumberWording.plural(sessions.count, "session"))?"
    }

    /// One line per session, at most 5, then "and N more sessions".
    var lines: [String] {
        let capped = CappedList(sessions)
        return capped.shown.map { "\($0.cli) · \($0.title) · pid \($0.pid)" } + [capped.moreLine(one: "session")].compactMap { $0 }
    }

    static let consequence = "Each process gets a stop signal after its pid is checked again. The session ends and anything "
        + "it has not saved is lost. This can’t be undone."

    /// The lines, then the consequence.
    var message: String { (lines + [Self.consequence]).joined(separator: "\n") }

    /// `Stop Session 48211`, `Stop 3 Sessions`.
    var confirmTitle: String {
        sessions.count == 1 ? "Stop Session \(sessions[0].pid)" : "Stop \(NumberWording.count(sessions.count)) Sessions"
    }
}

