import CoreGraphics

/// The fixed column widths of the frame's tables (the mock's `--cols` on `.th` and `.tr`), the one list of them: a table names
/// its columns here, so a screen holds no number (DS-R3) and a long name or a state in one cell never moves the columns of
/// the rows below (FE-L1). The name column takes what is left.
enum TableColumnWidth {
    /// A state glyph or a kind icon before the name.
    static let glyph: CGFloat = 20
    /// The selected row's action buttons; every row keeps the room, so selecting a row moves nothing.
    static let action: CGFloat = 172
    /// Activity › Sessions: the selected row's Stop (`112px`).
    static let sessionAction: CGFloat = 112
    /// Activity: the open tool call (`220px`).
    static let currentTool: CGFloat = 220
    /// Activity: the session's age (`96px`).
    static let age: CGFloat = 96
    /// Activity › Failures: the failure count (`64px`).
    static let failureCount: CGFloat = 64
    /// Activity › Failures: the selected row's Copy Command (`148px`).
    static let failureAction: CGFloat = 148
    /// The Agents table (`.split-agents .table.cfg .tr`: `minmax(0,1fr) 188px 92px 48px 92px`, 12 apart): the agent's own
    /// folder, found on this Mac, the track switch, the pin badge or button.
    static let agentFolder: CGFloat = 188
    static let agentFound: CGFloat = 92
    static let agentTrack: CGFloat = 48
    static let agentPin: CGFloat = 92
    /// Settings › CLIs: the Show and Balance switch columns, wide enough for the "Balance" head.
    static let settingsSwitch: CGFloat = 56
    /// A table's header line: the hit cell's 28 (the mock's final `.th{height:var(--h-hit)}`, which overrides its 30).
    static let headerHeight = SizeRole.hitCell
}

