import SwiftUI

/// The confirmation before a removal from Inbox or Clean touches a shared file (DS-R10 "remove confirmation"; RD-R11 "every
/// other removal path names the readers too"), drawn as the mock's confirmation card (`ConfirmCard`, out/overlay-stop.png):
/// "Remove N items?"; one item in the target block with every CLI that loses it (or, for a Clean log or cache section, what
/// moves where); several as one line each, at most 5 and "and N more items"; the Undo promise; Cancel (the default) and
/// `Remove N`, which is not red: only Stop is (PT9), and this removal has Undo.
struct RemoveConfirmation: View {
    struct Item: Identifiable, Hashable {
        let id: String
        let name: String
        /// The kind's icon (`.skills`, `.subagents`, `.hooks`).
        let icon: FrameIcon
        /// Every CLI that loses the item, hidden ones included (spec "Inferred": a hidden CLI is still named).
        let losers: [String]
        /// The line under the name when it is not "From <CLIs>": what the same press does to a log or cache section of Clean
        /// ("1,310 files older than 90 days, to the macOS Trash"), so the dialog names every target (FE-I).
        var detail: String?

        /// What happens to it: `detail`, else "From <CLIs>".
        var line: String { detail ?? RemoveConfirmation.fromLine(losers) }
    }

    let items: [Item]
    var isWorking = false
    let cancel: () -> Void
    let remove: () -> Void

    var body: some View {
        ConfirmCardOverlay(isWorking: isWorking, cancel: cancel) {
            if items.count == 1, let item = items.first {
                ConfirmCard(title: Self.title(items.count), target: .init(name: item.name, detail: item.line),
                            consequence: Self.consequence, note: Self.note) {
                    FrameGlyph(item.icon, side: SizeRole.icon16, ink: ColorRole.ink2)
                        .frame(width: SizeRole.agentTileSide, height: SizeRole.agentTileSide)
                } buttons: { buttons }
            } else {
                ConfirmCard(title: Self.title(items.count), consequence: Self.lines(items).joined(separator: "\n"), note: Self.note) {
                    buttons
                }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        CommandButton("Cancel", action: cancel)
            .keyboardShortcut(.defaultAction)
            .disabled(isWorking)
        CommandButton(Self.confirmTitle(items.count), icon: .trash, isLoading: isWorking, action: remove)
            .disabled(isWorking)
    }

    static func title(_ count: Int) -> String { "Remove \(NumberWording.plural(count, "item"))?" }
    static func confirmTitle(_ count: Int) -> String { "Remove \(NumberWording.count(count))" }
    static func fromLine(_ losers: [String]) -> String { "From \(CLINames.sentence(losers))" }

    static let consequence = "Shared files are removed for every CLI that reads them."
    static let note = "Undo puts everything back."

    /// Several items: one line each ("pdf-extract · From Claude Code and Codex"), at most 5, then "and N more items", then
    /// the consequence.
    static func lines(_ items: [Item]) -> [String] {
        let capped = CappedList(items)
        return capped.shown.map { "\($0.name) · \($0.line)" } + [capped.moreLine(one: "item"), consequence].compactMap { $0 }
    }
}
