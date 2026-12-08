import SwiftUI

/// The confirmation when a lit logo or tile is turned off and its file is read by other CLIs too (RD-R11 "Shared files"),
/// drawn as the mock's confirmation card (`ConfirmCard`, out/overlay-stop.png) over the whole window: the title names the
/// item and the agent, the target block the file(s), the consequence every other CLI that loses the item and the CLIs that
/// can keep it through their own folder; then Cancel (the default), `Remove for N CLIs` and, when someone can keep it,
/// `Copy to …, then remove`. Neither is red: only Stop is (PT9), and this removal has Undo. Pure wording in
/// `SharedFileConfirmation.Wording`.
struct SharedFileConfirmation: View {
    struct Wording: Hashable, Sendable {
        /// The CLI being turned off.
        let cli: String
        /// The files that would go, shown in mono.
        let files: [String]
        /// Every CLI that loses the item, `cli` included.
        let losers: [String]
        /// The CLIs that lose it but whose own folder is not among the files, so they can keep a copy.
        let savable: [String]
        /// Short names for the copy button ("Cursor", "Amp").
        var savableShort: [String] = []

        var others: [String] { losers.filter { $0 != cli } }

        var sentence: String {
            let what = files.joined(separator: " and ")
            let verb = files.count > 1 ? "are" : "is"
            let get = others.count > 1 ? "get" : "gets"
            // Another CLI reads the file but keeps the item from a folder of its own: only this CLI loses it.
            guard !others.isEmpty else {
                return "\(what) \(verb) read by other CLIs too, but each of them keeps the item from another folder, so only \(cli) loses it."
            }
            var text = "\(what) \(verb) also how \(CLINames.sentence(others)) \(get) it. Removing it from \(cli) removes it for "
                + "\(others.count > 1 ? "them" : "it") too."
            if !savable.isEmpty {
                text += " \(CLINames.sentence(savable)) can keep it with \(savable.count > 1 ? "their own copies" : "its own copy")."
            }
            return text
        }

        var removeTitle: String { "Remove for \(NumberWording.plural(losers.count, "CLI"))" }

        var copyTitle: String? {
            savable.isEmpty ? nil : "Copy to \((savableShort.isEmpty ? savable : savableShort).joined(separator: ", ")) first, then remove"
        }

        /// The title names the target: "Remove pdf-extract from Codex?".
        func title(_ itemName: String) -> String { "Remove \(itemName) from \(cli)?" }

        static let undoNote = "Undo puts it back for every CLI that loses it."
    }

    let itemName: String
    /// The kind's icon (`.skills`, `.subagents`) in the target block.
    let icon: FrameIcon
    let wording: Wording
    let cancel: () -> Void
    let removeForAll: () -> Void
    var copyThenRemove: (() -> Void)?

    var body: some View {
        ConfirmCardOverlay(cancel: cancel) {
            ConfirmCard(title: wording.title(itemName),
                        target: .init(name: itemName, lead: wording.cli, detail: wording.files.joined(separator: ", ")),
                        consequence: wording.sentence, note: Wording.undoNote) {
                FrameGlyph(icon, side: SizeRole.icon16, ink: ColorRole.ink2)
                    .frame(width: SizeRole.agentTileSide, height: SizeRole.agentTileSide)
            } buttons: {
                // Three buttons do not fit the card's width side by side: they stack, still at the trailing edge.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: OverlayRole.dialogButtonGap) { buttons }
                    VStack(alignment: .trailing, spacing: OverlayRole.dialogButtonGap) { buttons }
                }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        CommandButton("Cancel", action: cancel)
            .keyboardShortcut(.defaultAction)
        if let title = wording.copyTitle, let copyThenRemove {
            CommandButton(title, icon: .copyPlus, action: copyThenRemove)
        }
        CommandButton(wording.removeTitle, icon: .trash, action: removeForAll)
    }
}
