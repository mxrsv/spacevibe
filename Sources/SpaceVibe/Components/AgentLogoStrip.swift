import SwiftUI

/// One agent in an `AgentLogoStrip`: who it is, whether it can read the item, and the sentence its logo says on hover and to
/// VoiceOver ("Claude Code: has it", "Codex: missing").
struct AgentLogo: Hashable, Identifiable, Sendable {
    let cli: CLIIdentity
    let isLit: Bool
    let help: String

    var id: String { cli.id }
}

/// The strip of agent logos in a ranked row (SP-R6; the mock's `.r-cli`): one 16 pt logo per agent the page shows, in the
/// page's order, at full strength where the agent can read the item and dimmed (`OpacityRole.dim`) where it cannot. It is a
/// display, not a control: no hover, no pressed state, no pointer of its own and no action (turning an agent on or off is the
/// inspector's). Each logo is an accessibility element with its sentence, and the same sentence as its tooltip.
struct AgentLogoStrip: View {
    let logos: [AgentLogo]

    var body: some View {
        HStack(spacing: BlockRole.agentStripGap) {
            ForEach(logos) { logo in
                CLILogo(logo.cli, size: SizeRole.logo16)
                    .opacity(logo.isLit ? 1 : OpacityRole.dim)
                    .help(logo.help)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(logo.help)
            }
        }
        .frame(width: Self.width(count: logos.count), alignment: .leading)
    }

    /// The strip's width for `count` agents: every row has the same, so the meters beside it stand in one column.
    static func width(count: Int) -> CGFloat {
        guard count > 0 else { return 0 }
        return CGFloat(count) * SizeRole.logo16 + CGFloat(count - 1) * BlockRole.agentStripGap
    }
}
