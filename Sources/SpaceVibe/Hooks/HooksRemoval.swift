import Foundation

/// The Hooks page's removals on the one write path (AR4): `FrameWrite.removeMany` (`loadout.removeMany`, RB-E4) for one row,
/// `Remove All Dead` and the select-mode review alike, so each press is one Journal entry and one Undo. Hooks never ask for
/// confirmation: every removal has Undo. Only Claude Code members are named (Hooks are written only into Claude Code), so a
/// key Codex also holds keeps its Codex member.
enum HooksRemoval {
    /// The select-mode review's `Remove N Hooks`.
    static let selectedControl = "hooks:removeSelected"
    /// The idle panel's `Remove All Dead`.
    static let deadControl = "hooks:removeDead"

    /// One row's `Remove Hook`: its pending state shows on that row's button.
    static func control(for row: HooksListRow) -> String { "hooks:remove:\(row.id)" }

    /// One write for these rows; nil when none of them is writable.
    static func write(_ rows: [HooksListRow], registry: [CoreRegistryCLI], control: String? = nil) -> FrameWrite? {
        let writable = rows.filter(\.isWritable)
        guard let first = writable.first else { return nil }
        return FrameWrite.removeMany(writable.map(\.row), members: Set(writable.flatMap(\.removalIDs)), registry: registry,
                                     control: control ?? (writable.count == 1 ? self.control(for: first) : selectedControl))
    }
}
