import SwiftUI

/// The parts of the Skills panel (RS-T6; SP-R10 to SP-R14, the mock's `skills-c` right half): one continuous surface split into
/// sections by hairlines, a row of key figures, and one row per agent. New-frame blocks; the screen composes them and holds no
/// style of its own.

/// A hairline between two sections of a panel, or between two figures.
struct PanelDivider: View {
    var axis: Axis = .horizontal

    var body: some View {
        Rectangle()
            .fill(ColorRole.hairline)
            .frame(width: axis == .vertical ? StrokeRole.hairline : nil, height: axis == .horizontal ? StrokeRole.hairline : nil)
            .accessibilityHidden(true)
    }
}

/// One key figure (the mock's `.kf`): a quiet label, the figure large and bright, its unit beside it. One accessibility element
/// that reads "Sessions, 67 sessions".
struct PanelFigure: View {
    let label: String
    let value: String
    var unit: String?

    var body: some View {
        VStack(alignment: .leading, spacing: SpaceRole.step4) {
            // "Sessions · last 24 days" in a cell too narrow for it says "Last 24 days": the unit under it names the sessions.
            ViewThatFits(in: .horizontal) {
                labelText(label)
                if let short = Self.shortLabel(label) { labelText(short) }
            }
            .help(label)
            HStack(alignment: .firstTextBaseline, spacing: SpaceRole.step6) {
                FigureText(value, role: .windowFigure).foregroundStyle(ColorRole.ink).lineLimit(1)
                if let unit { Text(unit).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(label: label, value: value, unit: unit))
    }

    private func labelText(_ text: String) -> some View {
        Text(text).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1)
    }

    /// The part after the last middle dot, capitalised; nil for a label of one part.
    static func shortLabel(_ label: String) -> String? {
        guard let dot = label.range(of: " \u{00B7} ", options: .backwards) else { return nil }
        let tail = label[dot.upperBound...]
        return tail.isEmpty ? nil : tail.prefix(1).uppercased() + tail.dropFirst()
    }

    static func spoken(label: String, value: String, unit: String?) -> String {
        "\(label), \([value, unit].compactMap { $0 }.joined(separator: " "))"
    }
}

/// Figures side by side with a vertical hairline between them; each takes an equal share.
struct PanelFigureRow: View {
    let figures: [(label: String, value: String, unit: String?)]

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(figures.enumerated()), id: \.offset) { index, figure in
                if index > 0 {
                    PanelDivider(axis: .vertical).padding(.horizontal, SpaceRole.step16)
                }
                PanelFigure(label: figure.label, value: figure.value, unit: figure.unit)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - The agent row

/// How the panel says where an agent reads the skill from (the tone of that text).
enum PanelSourceTone: Hashable, Sendable {
    /// Its own folder, or another folder it reads: secondary ink.
    case normal
    /// More than one copy: the attention colour, because the copies are not kept in sync.
    case attention
    /// It cannot read the skill: tertiary ink.
    case quiet

    var ink: Color {
        switch self {
        case .normal: ColorRole.ink2
        case .attention: ColorRole.stateAttention
        case .quiet: ColorRole.ink3
        }
    }
}

/// An agent's own sessions of the skill, as the row's last columns draw them.
enum PanelMeasure: Hashable, Sendable {
    /// Counted for this agent: `share` of the agent that used it most. A zero keeps its figure and draws no meter.
    case count(Int, share: Double)
    /// Unmeasurable or unknown: an en dash, never 0 and no meter.
    case unknown
    /// The first usage scan is still running.
    case pending
    /// The agent does not have the skill: nothing to say.
    case none

    var spoken: String {
        switch self {
        case .count(let n, _): NumberWording.plural(n, "session")
        case .unknown: "Usage unknown"
        case .pending: "Counting"
        case .none: ""
        }
    }
}

/// What the row offers for the agent.
enum PanelAgentAction: Hashable, Sendable {
    case none
    /// A dashed "Add": the skill is copied into the agent's own folder.
    case add
    /// A trash icon: the agent's own copy is removed.
    case remove
}

/// One agent of the panel (the mock's `.ag`): the logo, the name, where the agent reads the skill from, its own sessions with a
/// small meter, and its action. The columns hold one width in every row, so a long name or source never moves the rows below
/// (FE-L1). The Add button takes the room of the sessions and the action together, since an agent that lacks the skill has
/// no sessions of it.
struct PanelAgentRow: View {
    let cli: CLIIdentity
    let source: String
    var tone: PanelSourceTone = .normal
    /// The source names a folder: a path is set in the monospace.
    var sourceIsPath = false
    let measure: PanelMeasure
    let action: PanelAgentAction
    /// A write on this row runs: the action shows its pending ring and takes no press.
    var isBusy = false
    let perform: () -> Void

    var body: some View {
        HStack(spacing: SpaceRole.step8) {
            CLILogo(cli, size: SizeRole.logo20)
            Text(verbatim: cli.name)
                .typeRole(.bodyText)
                .foregroundStyle(ColorRole.ink)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: BlockRole.panelAgentName, alignment: .leading)
                .help(cli.name)
            Text(verbatim: source)
                .typeRole(sourceIsPath ? .mono : .quiet)
                .foregroundStyle(tone.ink)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help(source)
            if action == .add {
                addButton.frame(width: BlockRole.panelTrailing, alignment: .trailing)
            } else {
                HStack(spacing: SpaceRole.step8) {
                    sessions
                    removeSlot
                }
            }
        }
        .frame(minHeight: BlockRole.panelAgentRow)
        .accessibilityElement(children: .contain)
    }

    // MARK: Sessions

    @ViewBuilder
    private var sessions: some View {
        HStack(spacing: SpaceRole.step8) {
            switch measure {
            case .count(let n, let share):
                if n > 0 {
                    ShareMeter(share: share, tone: .usage).frame(width: BlockRole.panelMeter)
                } else {
                    Color.clear.frame(width: BlockRole.panelMeter)
                }
                figure(NumberWording.compactCount(n), role: .quietMedium, ink: n > 0 ? ColorRole.ink : ColorRole.ink3)
            case .unknown:
                Color.clear.frame(width: BlockRole.panelMeter)
                figure(RankedSessionsCell.unknownText, role: .quiet, ink: ColorRole.ink3)
            case .pending:
                Color.clear.frame(width: BlockRole.panelMeter)
                figure(FrameStatTile.pending, role: .quiet, ink: ColorRole.ink3)
            case .none:
                Color.clear.frame(width: BlockRole.panelMeter + SpaceRole.step8 + BlockRole.panelCount)
            }
        }
        .help(measure.spoken)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(measure == .none ? "" : "Sessions")
        .accessibilityValue(measure.spoken)
        .accessibilityHidden(measure == .none)
    }

    private func figure(_ text: String, role: TypeRole, ink: Color) -> some View {
        FigureText(text, role: role)
            .foregroundStyle(ink)
            .lineLimit(1)
            .frame(width: BlockRole.panelCount, alignment: .trailing)
    }

    // MARK: Actions

    @ViewBuilder
    private var removeSlot: some View {
        if action == .remove {
            Button(action: perform) {
                if isBusy { PendingMark() } else { SpaceVibeIcon(frame: .trash, size: .small) }
            }
            .buttonStyle(PushButtonStyle(.quiet, size: .small))
            .focusEffectDisabled()
            .disabled(isBusy)
            .help(Self.removeHelp(cli))
            .accessibilityLabel(Self.removeHelp(cli))
            .frame(width: BlockRole.panelAction)
        } else {
            Color.clear.frame(width: BlockRole.panelAction)
        }
    }

    private var addButton: some View {
        Button(action: perform) {
            HStack(spacing: SpaceRole.step4) {
                if isBusy { PendingMark() } else { SpaceVibeIcon(frame: .plus, size: .small) }
                Text("Add")
            }
        }
        .buttonStyle(PanelAddButtonStyle())
        .focusEffectDisabled()
        .disabled(isBusy)
        .help(Self.addHelp(cli))
        .accessibilityLabel(Self.addHelp(cli))
    }

    static func addHelp(_ cli: CLIIdentity) -> String { "Add to \(cli.name)" }
    static func removeHelp(_ cli: CLIIdentity) -> String { "Remove from \(cli.name)" }
}

/// The small dashed-outline "Add" of a panel row (the mock's `.ag .add`): the link colour on a dashed edge, the same dashed
/// edge as a tile that is off. Hover and press tint it; disabled fades it; the pointing hand and the whole button as the hit area. It draws no keyboard-focus bar: only `PushButtonStyle` may read the
/// ancestor's focus (`FramePolicyTests.ownFocusOnly`).
struct PanelAddButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PanelAddButtonBody(configuration: configuration)
    }
}

private struct PanelAddButtonBody: View {
    let configuration: ButtonStyle.Configuration
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.materialLook) private var look
    @State private var hovering = false

    var body: some View {
        let shape = CornerRoleShape(RadiusRole.controlCorner(look))
        let tint: Color? = configuration.isPressed ? ColorRole.selectionFill : hovering && isEnabled ? ColorRole.hoverFill : nil
        configuration.label
            .typeRole(.quietMedium)
            .foregroundStyle(ColorRole.link)
            .lineLimit(1)
            .padding(.horizontal, SpaceRole.step8)
            .frame(minHeight: SizeRole.controlSmall)
            .background {
                if let tint { shape.fill(tint) }
            }
            .overlay {
                shape.strokeBorder(ColorRole.offTileEdge, style: StrokeStyle(lineWidth: StrokeRole.hairline, dash: [SpaceRole.step4, SpaceRole.step2]))
            }
            .opacity(isEnabled ? 1 : OpacityRole.disabled)
            .contentShape(shape)
            .pointerCursor()
            .onHover { hovering = $0 }
    }
}
