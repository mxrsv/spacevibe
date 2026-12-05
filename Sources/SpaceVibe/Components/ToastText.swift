import AppKit
import SwiftUI

/// The wording and line rules of the toast card (RD-R17; the mock's `overlay-undo` and `overlay-toast-partial`). Pure apart
/// from measuring with AppKit's text layout.
enum ToastText {
    /// A refused write shows at most this many lines until Details opens it (RD-R17).
    static let refusedLineLimit = 3

    static let nothingChanged = "Nothing changed."

    /// The write toast's usual action.
    static let undoTitle = "Undo"

    /// What the core puts in place of a recognisable credential in the commands it reports (`redact.Mark`, S-R3).
    static let credentialMark = "•••"

    /// Copy Command's toast when the command the app holds had credentials masked: the copy has the mark, not the secret.
    static let copiedMasked = "Copied the command with its credentials masked as •••; put them back before you run it."

    /// Copy Command's toast: `plain` (each page's own wording), or `copiedMasked` when `command` holds the core's mark.
    static func copiedCommand(_ command: String, plain: String) -> String {
        command.contains(credentialMark) ? copiedMasked : plain
    }

    /// What VoiceOver hears for a toast: the sentence, then the action it offers, so Undo is known to be in reach
    /// ("Removed ponytail. Undo available.").
    static func spoken(_ message: String, action: String?) -> String {
        action.map { "\(message). \($0) available." } ?? message
    }

    /// The reassurance comes first, so a clamped toast still says nothing changed: "Couldn't remove x: y. Nothing changed."
    /// reads "Nothing changed. Couldn't remove x: y." A message without it is left as it is.
    static func refusedMessage(_ message: String) -> String {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasSuffix(nothingChanged), trimmed != nothingChanged else { return trimmed }
        let rest = trimmed.dropLast(nothingChanged.count).trimmingCharacters(in: .whitespaces)
        return "\(nothingChanged) \(rest)"
    }

    /// A toast's message as the card draws it (`ToastCard`): the first sentence as what happened, without its full stop, and
    /// the rest as the quiet line under it ("Removed skill pdf-extract. Kept in SpaceVibe's trash for up to 30 days." reads
    /// "Removed skill pdf-extract" over "Kept in SpaceVibe's trash for up to 30 days."). A sentence ends at ". " before a
    /// capital letter or a home path ("Moved 1 of 2. ~/.codex/cache stayed…"), so a dot inside a path or a version never cuts. A refusal puts "Nothing changed." first (`refusedMessage`).
    struct Parts: Equatable, Sendable {
        let title: String
        let lines: [String]

        /// The whole message again, for VoiceOver.
        var spoken: String { ([title] + lines).joined(separator: ". ") }
    }

    static func parts(_ message: String, refused: Bool = false) -> Parts {
        let text = refused ? refusedMessage(message) : message.trimmingCharacters(in: .whitespacesAndNewlines)
        var cut: String.Index?
        var index = text.startIndex
        while index < text.endIndex {
            let next = text.index(after: index)
            if text[index] == ".", next < text.endIndex, text[next] == " " {
                let after = text.index(after: next)
                if after < text.endIndex, text[after].isUppercase || text[after] == "~" {
                    cut = index
                    break
                }
            }
            index = next
        }
        guard let cut else {
            return Parts(title: text.hasSuffix(".") && !text.hasSuffix("...") ? String(text.dropLast()) : text, lines: [])
        }
        let rest = text[text.index(cut, offsetBy: 2)...].trimmingCharacters(in: .whitespaces)
        return Parts(title: String(text[..<cut]), lines: rest.isEmpty ? [] : [rest])
    }

    /// How many lines `text` takes at `width` in `role`, as the toast lays it out (word wrapping, the role's line box).
    static func lineCount(_ text: String, width: CGFloat, role: TypeRole = .bodyText) -> Int {
        guard !text.isEmpty else { return 0 }
        guard width > 0 else { return Int.max }
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byWordWrapping
        style.minimumLineHeight = role.lineHeight
        style.maximumLineHeight = role.lineHeight
        let attributed = NSAttributedString(string: text, attributes: [.font: role.nsFont, .paragraphStyle: style])
        let box = attributed.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                          options: [.usesLineFragmentOrigin, .usesFontLeading])
        // A hair of slack: AppKit's height can land a fraction above a whole number of lines.
        return max(1, Int((box.height / role.lineHeight - 0.05).rounded(.up)))
    }

    /// Details is offered only when the message needs more than the limit; before the width is known (0) it is not.
    static func needsDetails(_ text: String, width: CGFloat, role: TypeRole = .bodyText) -> Bool {
        width > 0 && lineCount(text, width: width, role: role) > refusedLineLimit
    }

    /// The line limit drawn: 3, or none once Details is open.
    static func lineLimit(expanded: Bool) -> Int? { expanded ? nil : refusedLineLimit }

    /// What VoiceOver announces: a write politely, a refusal at high priority (RD-R16 "Announcements").
    @MainActor
    static func announce(_ message: String, refused: Bool) {
        var spoken = AttributedString(message)
        spoken.accessibilitySpeechAnnouncementPriority = refused ? .high : .default
        AccessibilityNotification.Announcement(spoken).post()
    }
}
