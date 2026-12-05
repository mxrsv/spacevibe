import SwiftUI

/// What an agent tile draws: the app's own brand mark of a CLI, one colour (Claude Code and Codex, the agents the core reports,
/// PT-R5), or the first letter of an agent with no mark yet.
enum AgentTileGlyph: Hashable, Sendable {
    case mark(CoreLimitsCLI)
    case letter(String)

    /// The first letter of a name, upper-cased; "?" for an empty one.
    static func letter(of name: String) -> AgentTileGlyph {
        .letter(name.first.map { String($0).uppercased() } ?? "?")
    }
}

/// An agent logo tile (`chip(key, has)`, mock D14 O5, S21, D32): 20 x 20, 6 corner, the mark 13 pt in one colour, or the first
/// letter at 12 pt 500. One treatment for every agent, no brand colours. The name is the tile's accessible name and tooltip.
struct AgentLogoTile: View {
    enum Presence: Hashable, Sendable, CaseIterable {
        /// The agent has it: `installedAgentTileFill`, `ink`.
        case installed
        /// The agent lacks it: no fill, no ring, `ink3`, the mark at 75 %.
        case missing
        /// Identity only (sidebar, agent rows, the Agents table): drawn as installed.
        case neutral
        /// Missing, and worth adding (list rows and task lists): a dashed `worthRing`, `worthFill`, `suggestInk` glyph.
        case worthAdding

        var fill: Color {
            switch self {
            case .installed, .neutral: ColorRole.installedAgentTileFill
            case .missing: .clear
            case .worthAdding: ColorRole.worthFill
            }
        }

        var ink: Color {
            switch self {
            case .installed, .neutral: ColorRole.ink
            case .missing: ColorRole.ink3
            case .worthAdding: ColorRole.suggestInk
            }
        }

        /// The mark's own opacity; a letter keeps full opacity (`.ag svg` only).
        var markOpacity: Double {
            switch self {
            case .installed, .neutral: 1
            case .missing: OpacityRole.missingAgentMark
            case .worthAdding: OpacityRole.worthAgentMark
            }
        }

        /// What VoiceOver and the tooltip add after the name (`chip`'s `title`).
        var spoken: String {
            switch self {
            case .installed: ", installed"
            case .missing, .worthAdding: ", not installed"
            case .neutral: ""
            }
        }
    }

    let name: String
    let glyph: AgentTileGlyph
    var presence: Presence = .neutral
    /// Said after the name instead of the presence's words: an Inbox Balance row's ", cannot read it" (mock S60).
    var note: String?

    init(_ name: String, glyph: AgentTileGlyph, presence: Presence = .neutral, note: String? = nil) {
        self.name = name
        self.glyph = glyph
        self.presence = presence
        self.note = note
    }

    private var spoken: String { name + (note.map { ", \($0)" } ?? presence.spoken) }

    var body: some View {
        content
            .foregroundStyle(presence.ink)
            .frame(width: SizeRole.agentTileSide, height: SizeRole.agentTileSide)
            .background(presence.fill, in: CornerRoleShape(.radius(RadiusRole.step6)))
            .overlay {
                if presence == .worthAdding {
                    CornerRoleShape(.radius(RadiusRole.step6))
                        .strokeBorder(ColorRole.worthRing,
                                      style: StrokeStyle(lineWidth: StrokeRole.hairline, dash: FigureListRole.worthDash))
                }
            }
            .help(spoken)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
    }

    @ViewBuilder private var content: some View {
        switch glyph {
        case .mark(let cli):
            // `CLILogo` holds the app's brand marks; only its shape is used, as a mask, so the mark takes the tile's one
            // colour (mock D32) rather than the logo's brand ink.
            Rectangle()
                .fill(presence.ink)
                .mask(CLILogo(Self.identity(cli), size: FigureListRole.agentMark))
                .frame(width: FigureListRole.agentMark, height: FigureListRole.agentMark)
                .opacity(presence.markOpacity)
        case .letter(let value):
            letter(value)
        }
    }

    /// The registry identity `CLILogo` draws a CLI's mark by.
    static func identity(_ cli: CoreLimitsCLI) -> CLIIdentity {
        switch cli {
        case .claude: .claude
        case .codex: .codex
        case .gemini: CLIIdentity(id: "gemini", name: cli.label)
        }
    }

    private func letter(_ value: String) -> some View {
        Text(String(value.prefix(1))).typeRole(.quietMedium).lineLimit(1)
    }
}

/// A strip of agent tiles in the order given (pinned order, mock S9, S16), 4 apart (`base.css` `.strip{gap:4px}`).
struct AgentLogoStrip: View {
    struct Entry: Hashable, Sendable, Identifiable {
        let name: String
        let glyph: AgentTileGlyph
        let presence: AgentLogoTile.Presence
        var note: String?
        var id: String { name }
    }

    let entries: [Entry]

    var body: some View {
        HStack(spacing: SpaceRole.step4) {
            ForEach(entries) { AgentLogoTile($0.name, glyph: $0.glyph, presence: $0.presence, note: $0.note) }
        }
        .fixedSize()
    }
}
