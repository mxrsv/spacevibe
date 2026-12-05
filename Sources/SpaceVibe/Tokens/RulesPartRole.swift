import SwiftUI

// The dark mock's Rules parts (`pages/rules.mjs`: `.rl-head`, `.rl-list li`, `.rl-codex-list`, `.rl-dd`, `.rl-caps`,
// `.rl-rules li`, `.kv.flush`): the column widths and the few heights the scales in `LayoutRole` do not name. Components read
// these, never a literal (RB-F3).
enum RulesPartRole {
    /// The file list's grid (`minmax(0,1fr) 38px 40px 40px 40px 56px`, 8 apart): the Rules column, each verdict column and
    /// the wide-allow column.
    static let rulesColumn: CGFloat = 38
    static let verdictColumn: CGFloat = 40
    static let wideColumn: CGFloat = 56
    static let columnGap = SpaceRole.step8
    /// The column head over the file rows (`.rl-head`): 24 high.
    static let headHeight = SizeRole.badgeHeight
    /// The name to its scope word (`.f-name` gap 8), and the wide mark's glyph to its count (`.f-wide` gap 4).
    static let nameGap = SpaceRole.step8
    static let wideGap = SpaceRole.step4
    /// The unlock and lock marks of a row (`I('unlock', 13)`, `.mk`).
    static let markGlyph: CGFloat = 13
    /// The read-only agents under the files (`.rl-codex-list`): 12 above the hairline and 12 under it.
    static let readOnlyGap = SpaceRole.step12
    /// A verdict dropdown (`.rl-dd`): 70 wide in a rule row, 32 high, padding 0 6 0 12, the caret 6 from the word; in a
    /// capability cell it hugs its word with padding 0 4 0 8 and 4 to the caret.
    static let verdictPillWidth: CGFloat = 70
    static let verdictPillHeight = SizeRole.pillHeight
    static let verdictPillLeading = SpaceRole.step12
    static let verdictPillTrailing = SpaceRole.step6
    static let verdictPillGap = SpaceRole.step6
    static let cellPillLeading = SpaceRole.step8
    static let cellPillTrailing = SpaceRole.step4
    static let cellPillGap = SpaceRole.step4
    /// The caret of a verdict dropdown (`chevDown`, 13).
    static let caretGlyph: CGFloat = 13
    /// A rule row in the panel (`.rl-rules li`): 40 high, its parts 8 apart.
    static let ruleRowHeight = SizeRole.listRow
    static let ruleRowGap = SpaceRole.step8
    /// The capability grid (`.rl-caps`): six columns 8 apart; the label 4 above its control, its unlock mark 6 after it.
    static let capabilityGap = SpaceRole.step8
    static let capabilityLabelGap = SpaceRole.step4
    static let capabilityMarkGap = SpaceRole.step6
    /// "Mixed" in a cell (`.rl-mixed`): 32 high, 8 in.
    static let mixedLeading = SpaceRole.step8
    /// A key and value row of a read-only summary (`.rl-codex div`): 8 above and below, the first 0 above.
    static let factRowPadding = SpaceRole.step8
}
