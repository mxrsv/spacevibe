import SwiftUI

// The Hooks page's list parts of the dark mock (`src/pages/hooks.mjs`, system.md section 3: "Hooks' event labels are a
// quieter, page-local part"): the event label over a group, the matcher chip, and one hook row's columns. Tokens only; the
// screen hands in the words.

/// The quiet event label over a group of Hook rows (`.hk .all li.grp`): 36 high (32 when first), the event at 13/500 `ink2`
/// and its count at 13 `ink3`, 6 apart, sitting on the bottom with 6 under it. Quieter than `ListGroupHead`: an event is a
/// place in the lifecycle, not a group to act on.
struct HookEventHead: View {
    let event: String
    let count: String
    var isFirst = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: SpaceRole.step6) {
            Text(verbatim: event).typeRole(.bodyMedium).foregroundStyle(ColorRole.ink2).lineLimit(1)
            FigureText(count, role: .bodyText).foregroundStyle(ColorRole.ink3).lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SpaceRole.step8)
        .padding(.bottom, SpaceRole.step6)
        .frame(height: isFirst ? FigureListRole.groupHeadFirstHeight : FigureListRole.groupHeadHeight, alignment: .bottomLeading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A Hook's matcher (`.hk-m`): monospace 12 in `ink2` (`ink3` on an idle row) inside a 20 high chip with a 1 pt
/// `controlBorder` edge, radius 6, 6 at the sides; a long matcher ends in an ellipsis.
struct MatcherChip: View {
    let matcher: String
    var isQuiet = false

    var body: some View {
        Text(verbatim: matcher)
            .typeRole(.mono)
            .foregroundStyle(isQuiet ? ColorRole.ink3 : ColorRole.ink2)
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, SpaceRole.step6)
            .frame(height: SizeRole.agentTileSide)
            .overlay(CornerRoleShape(.radius(RadiusRole.step6)).strokeBorder(ColorRole.controlBorder, lineWidth: StrokeRole.hairline))
            // A text that cannot fit never draws past the chip's edge.
            .clipShape(CornerRoleShape(.radius(RadiusRole.step6)))
            .help("Matcher \(matcher)")
            .accessibilityLabel("Matcher \(matcher)")
    }
}

/// What a Hook row's marker after its name says (`.mk`): a dead Hook's missing script (`link-off`, amber) or a read-only
/// project Hook (`lock`, `ink3`).
enum HookRowMarker: Hashable, Sendable {
    case dead, readOnly

    var icon: FrameIcon { self == .dead ? .linkOff : .lockSimple }
    var ink: Color { self == .dead ? ColorRole.stateAttention : ColorRole.ink3 }
}

/// The figures at a Hook row's right: runs counted (dimmed at 0), one word across both columns ("unmeasurable"), or a
/// pending block while the scan counts.
enum HookRowRuns: Hashable, Sendable {
    case runs(String, isIdle: Bool)
    case word(String, help: String)
    case pending
}

/// One Hook row's columns (`.hk .all li`, grid `20px 1fr 84px 44px`, 12 apart): the agent tile, the command's name in
/// monospace 12 (`ink3` on an idle row), its marker and its matcher chip, the runs right-aligned in 84 (13/500, `ink2` and
/// regular when 0), then the errors in 44: the alert glyph and the count in `stateCritical`, or nothing. Put it inside a
/// `ListRowSurface`.
struct HookRowColumns: View {
    let agent: AgentLogoStrip.Entry
    let name: String
    var marker: HookRowMarker?
    var markerHelp = ""
    var matcher: String?
    let runs: HookRowRuns
    /// Errors in the last 7 days, shown only above 0.
    var errors: String?
    var errorsHelp = ""

    var body: some View {
        let idle = if case .runs(_, true) = runs { true } else { false }
        HStack(spacing: SpaceRole.step12) {
            AgentLogoTile(agent.name, glyph: agent.glyph, presence: agent.presence, note: agent.note)
            HStack(spacing: SpaceRole.step8) {
                Text(verbatim: name)
                    .typeRole(.mono)
                    .foregroundStyle(idle ? ColorRole.ink3 : ColorRole.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if let marker {
                    FrameGlyph(marker.icon, side: FigureListRole.markerIcon, ink: marker.ink, label: markerHelp.isEmpty ? nil : markerHelp)
                        .help(markerHelp)
                        .fixedSize()
                }
                if let matcher {
                    MatcherChip(matcher: matcher, isQuiet: idle)
                        .layoutPriority(-1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            figures
        }
    }

    @ViewBuilder private var figures: some View {
        switch runs {
        case .runs(let figure, let isIdle):
            FigureText(figure, role: isIdle ? .bodyText : .bodyMedium)
                .foregroundStyle(isIdle ? ColorRole.ink2 : ColorRole.ink)
                .lineLimit(1)
                .frame(width: FigureListRole.hookRunsColumn, alignment: .trailing)
            errorColumn
        case .word(let word, let help):
            Text(word)
                .typeRole(.quiet)
                .foregroundStyle(ColorRole.ink3)
                .lineLimit(1)
                .help(help)
                .frame(width: FigureListRole.hookRunsColumn, alignment: .trailing)
            Color.clear.frame(width: FigureListRole.hookErrorsColumn, height: 0)
        case .pending:
            SkeletonBlock(width: FigureListRole.statPendingWidth, height: PendingRole.skeletonLineHeight,
                          corner: .radius(PendingRole.skeletonLineCorner))
                .frame(width: FigureListRole.hookRunsColumn, alignment: .trailing)
                .accessibilityLabel("Counting runs")
            Color.clear.frame(width: FigureListRole.hookErrorsColumn, height: 0)
        }
    }

    @ViewBuilder private var errorColumn: some View {
        HStack(spacing: SpaceRole.step4) {
            if let errors {
                FrameGlyph(.warning, side: SizeRole.icon12, ink: ColorRole.stateCritical)
                FigureText(errors, role: .bodyMedium).foregroundStyle(ColorRole.stateCritical).lineLimit(1)
            }
        }
        .help(errorsHelp)
        .frame(width: FigureListRole.hookErrorsColumn, alignment: .trailing)
    }
}
