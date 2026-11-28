import SwiftUI

/// Colour means the CLI everywhere it appears.
extension InventoryCLI {
    var label: String {
        // The two CLIs the v5 pages draw; an id beyond them (never seen by v5 code) reads as itself.
        self == .claude ? "Claude Code" : self == .codex ? "Codex" : rawValue
    }

    /// For bars and dots.
    var fill: Color { self == .claude ? Palette.claude : Palette.codex }
    /// For text in the CLI's colour.
    var ink: Color { self == .claude ? Palette.claudeInk : Palette.codexInk }
    var tint: Color { self == .claude ? Palette.claudeTint : Palette.codexTint }
}
