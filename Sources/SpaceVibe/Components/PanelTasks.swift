import SwiftUI

/// The parts of the Skills panel's task lists (RS-T7; SP-R9, the mock's `skills-c-idle` right half): a section head, a task row,
/// a quiet mark, a line of quiet text and a link row. New-frame blocks; the screen composes them and holds no style of its own.

/// A section's head: its title on the left, a quiet count on the right ("Never ran", "4 skills").
struct PanelSectionHead: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack(spacing: SpaceRole.step8) {
            Text(title).typeRole(.bodyMedium).foregroundStyle(ColorRole.ink).lineLimit(1)
            Spacer(minLength: SpaceRole.step8)
            if let trailing, !trailing.isEmpty { Text(trailing).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1) }
        }
        .padding(.horizontal, SpaceRole.step16)
        .padding(.top, SpaceRole.step16)
        .padding(.bottom, SpaceRole.step8)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// One task of a list: the skill's name over the agent logo strip and a quiet note, and on the right whatever the row offers
/// (buttons, a mark). The name area is one button that selects the skill (`choose`); the right side keeps its own controls. The
/// name is cut with an ellipsis and says its full text on hover.
struct PanelTaskRow<Trailing: View>: View {
    let name: String
    let logos: [AgentLogo]
    /// "added 41 days ago", "36 sessions"; nil where there is nothing to say.
    var note: String?
    /// What VoiceOver reads for the name area.
    let spoken: String
    let choose: () -> Void
    @ViewBuilder var trailing: Trailing

    @State private var hovering = false

    var body: some View {
        HStack(spacing: SpaceRole.step12) {
            Button(action: choose) {
                VStack(alignment: .leading, spacing: SpaceRole.step4) {
                    Text(verbatim: name)
                        .typeRole(.bodyText)
                        .foregroundStyle(hovering ? ColorRole.link : ColorRole.ink)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(name)
                    HStack(spacing: SpaceRole.step8) {
                        AgentLogoStrip(logos: logos)
                        if let note { Text(note).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .pointerCursor()
            .onHover { hovering = $0 }
            .accessibilityLabel(spoken)
            .accessibilityHint("Shows its details")
            // The controls keep their size: in a narrow panel the name gives way, never a button's title.
            trailing.fixedSize()
        }
        .padding(.horizontal, SpaceRole.step16)
        .padding(.vertical, SpaceRole.step8)
    }
}

/// The quiet mark that stands where buttons would (the mock's `.chip`): an optional glyph and a word on a raised capsule. It says
/// why the row has no action, in its title and to VoiceOver.
struct PanelStatusMark: View {
    let text: String
    var icon: FrameIcon?
    var help: String?

    var body: some View {
        HStack(spacing: SpaceRole.step4) {
            if let icon { FrameGlyph(icon, side: SizeRole.icon12, ink: ColorRole.ink3) }
            Text(text).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1)
        }
        .padding(.horizontal, SpaceRole.step8)
        .frame(height: SizeRole.controlSmall)
        .background(ColorRole.raisedSurface, in: CornerRoleShape(.capsule))
        .fixedSize()
        .help(help ?? text)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(help ?? text)
    }
}

/// A line of quiet text in a section that has no rows ("Nothing to decide.").
struct PanelQuietLine: View {
    let text: String

    var body: some View {
        Text(text)
            .typeRole(.quiet)
            .foregroundStyle(ColorRole.ink3)
            .padding(.horizontal, SpaceRole.step16)
            .padding(.vertical, SpaceRole.step8)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A link row at the end of a section (the mock's "See all 9 skills…"): the link ink, a caret at the right edge.
struct PanelLinkRow: View {
    let title: String
    let perform: () -> Void

    var body: some View {
        Button(action: perform) {
            HStack(spacing: SpaceRole.step8) {
                Text(title).typeRole(.quietMedium).foregroundStyle(ColorRole.link).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: SpaceRole.step8)
                FrameGlyph(.caretDown, side: SizeRole.icon12, ink: ColorRole.ink3).rotationEffect(BlockRole.caretTowardEnd)
            }
            .padding(.horizontal, SpaceRole.step16)
            .padding(.vertical, SpaceRole.step8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .pointerCursor()
        .help(title)
        .accessibilityLabel(title)
    }
}

// MARK: - The removal review (RS-T9)

/// One skill of the removal review (the mock's `skills-c-select` right half): its name over the agent logo strip and a quiet fact
/// ("2 folders · 2 agents read them"), and on the right a small icon button that takes it out of the selection. The name is cut
/// with an ellipsis and says its full text on hover.
struct PanelReviewRow: View {
    let name: String
    let logos: [AgentLogo]
    let fact: String
    /// A second quiet line: what else the removal takes ("Also removes pdf-link"). Nil when it takes nothing more.
    var also: String? = nil
    /// The icon button's sentence (tooltip and VoiceOver): "Take out of the selection".
    let untickHelp: String
    let untick: () -> Void

    var body: some View {
        HStack(spacing: SpaceRole.step12) {
            VStack(alignment: .leading, spacing: SpaceRole.step4) {
                Text(verbatim: name)
                    .typeRole(.bodyText)
                    .foregroundStyle(ColorRole.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(name)
                HStack(spacing: SpaceRole.step8) {
                    AgentLogoStrip(logos: logos)
                    Text(verbatim: fact).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1).truncationMode(.tail)
                }
                if let also {
                    Text(verbatim: also).typeRole(.quiet).foregroundStyle(ColorRole.ink2).lineLimit(2).truncationMode(.tail).help(also)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button(action: untick) { SpaceVibeIcon(frame: .x, size: .small) }
                .buttonStyle(PushButtonStyle(.icon, size: .small))
                .focusEffectDisabled()
                .help(untickHelp)
                .accessibilityLabel("\(untickHelp): \(name)")
        }
        .padding(.horizontal, SpaceRole.step16)
        .padding(.vertical, SpaceRole.step8)
    }
}

/// The note under a panel's rows: a warning glyph in the attention colour and the sentence, on the raised surface. It is the
/// shared-file warning's pairing (`PerCLISheet`) given a ground, so it reads as one block in a long panel.
struct PanelNoteBox: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: SpaceRole.step8) {
            FrameGlyph(.warningFill, side: SizeRole.icon12, ink: ColorRole.stateAttention, label: "Needs attention")
            Text(verbatim: text)
                .typeRole(.quiet)
                .foregroundStyle(ColorRole.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(SpaceRole.step12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ColorRole.raisedSurface, in: CornerRoleShape(.radius(RadiusRole.step8)))
        .padding(.horizontal, SpaceRole.step16)
        .padding(.vertical, SpaceRole.step12)
        .accessibilityElement(children: .combine)
    }
}
