import SwiftUI

// The Inbox's list and panel parts of the dark mock (`src/pages/inbox.mjs`, mock S50 to S62, S104, S106): the kind tile, a
// finding row's columns, the severity glyph that leads a group head, the kept foot under the list, the code block and the
// pace head of the panel. Tokens only; the screen hands in the words.

/// The kind tile (`.kind-tile`): 24 x 24, radius 8, `raisedSurface` with the 14 pt glyph in `ink2`; on a selected row
/// `selectedRowTileFill` and `ink` (`.ib .all li.on .kind-tile`). The glyph is the sidebar icon of the page the finding comes
/// from (mock D13).
struct KindTile: View {
    let icon: FrameIcon
    /// What the tile says it is ("Hook"), its tooltip and accessible name.
    let word: String

    @Environment(\.listRowLight) private var light

    var body: some View {
        FrameGlyph(icon, side: FigureListRole.kindTileGlyph, ink: light.isSelected ? ColorRole.ink : ColorRole.ink2)
            .frame(width: PanelRole.kindTileSide, height: PanelRole.kindTileSide)
            .background(light.isSelected ? ColorRole.selectedRowTileFill : ColorRole.raisedSurface,
                        in: CornerRoleShape(.radius(RadiusRole.step8)))
            .frame(width: FigureListRole.rankColumn, alignment: .leading)
            .help(word)
            .accessibilityLabel(word)
    }
}

/// One finding row's columns (`.ib .all li`, mock S53): the kind tile, the name (monospace 12 for a command or a pattern,
/// `ink2` on a kept row), the agent strip, then `trailing`: the one grey fact (`FindingFact`) or a kept row's button. Put it
/// inside a `ListRowSurface`.
struct FindingRowColumns<Trailing: View>: View {
    let icon: FrameIcon
    let kindWord: String
    let name: String
    var isMono = false
    /// A kept row (`.ib-kept .nm`): the name in `ink2`.
    var isQuiet = false
    let strip: [AgentLogoStrip.Entry]
    private let trailing: Trailing

    @Environment(\.listRowLight) private var light

    init(icon: FrameIcon, kindWord: String, name: String, isMono: Bool = false, isQuiet: Bool = false,
         strip: [AgentLogoStrip.Entry], @ViewBuilder trailing: () -> Trailing) {
        self.icon = icon
        self.kindWord = kindWord
        self.name = name
        self.isMono = isMono
        self.isQuiet = isQuiet
        self.strip = strip
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: SpaceRole.step12) {
            KindTile(icon: icon, word: kindWord)
            Text(name)
                .typeRole(isMono ? .mono : .bodyText)
                .foregroundStyle(isQuiet ? ColorRole.ink2 : ColorRole.ink)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            AgentLogoStrip(entries: strip)
            trailing
        }
    }
}

/// The one grey fact at a finding row's right (`.ib-fact`): 12 pt `ink3` (`ink2` on the selected row), right-aligned in 96.
struct FindingFact: View {
    let text: String

    @Environment(\.listRowLight) private var light

    init(_ text: String) { self.text = text }

    var body: some View {
        FigureText(text, role: .quiet)
            .foregroundStyle(light.isSelected ? ColorRole.ink2 : ColorRole.ink3)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(width: FigureListRole.findingFactColumn, alignment: .trailing)
    }
}

/// How much a group of findings needs the owner, as its head draws it once (mock S52): a shape per level.
enum FindingSeverityMark: Hashable, Sendable {
    case critical, attention, info

    var icon: FrameIcon {
        switch self {
        case .critical: .warning
        case .attention: .circleExclamationPoint
        case .info: .info
        }
    }

    var ink: Color {
        switch self {
        case .critical: ColorRole.stateCritical
        case .attention: ColorRole.stateAttention
        case .info: ColorRole.ink3
        }
    }

    /// The glyph's tooltip and accessible name (the mock's `SEV` words).
    var words: String {
        switch self {
        case .critical: "Critical"
        case .attention: "Needs attention"
        case .info: "For your information, not a warning"
        }
    }
}

/// The glyph that leads an Inbox group head (`.g-sev`, 17 pt).
struct FindingSeverityGlyph: View {
    let mark: FindingSeverityMark

    var body: some View {
        FrameGlyph(mark.icon, side: FigureListRole.severityGlyph, ink: mark.ink, label: mark.words)
            .help(mark.words)
    }
}

/// The kept foot under the Inbox list (`.ib-foot`, mock S55): a hairline, then the 40 pt toggle "N kept · Show ›" (the
/// bookmark and chevron in `ink3`, the count `ink2`, the verb `ink`); open, "Hide ⌄" and the kept rows under it. The rows
/// are the screen's (`ListRowSurface`s); they line up with the list's rows above, 8 outside the card's text edge.
struct KeptFoot<Rows: View>: View {
    let count: Int
    let isOpen: Bool
    let toggle: () -> Void
    private let rows: Rows

    @State private var isHovered = false

    init(count: Int, isOpen: Bool, toggle: @escaping () -> Void, @ViewBuilder rows: () -> Rows) {
        self.count = count
        self.isOpen = isOpen
        self.toggle = toggle
        self.rows = rows()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: toggle) {
                HStack(spacing: SpaceRole.step6) {
                    FrameGlyph(.bookmark, side: SizeRole.icon14, ink: ColorRole.ink3)
                    FigureText("\(NumberWording.count(count)) kept", role: .quiet).foregroundStyle(ColorRole.ink2)
                    Text("·").typeRole(.quiet).foregroundStyle(ColorRole.ink3)
                    Text(isOpen ? "Hide" : "Show").typeRole(.quiet).foregroundStyle(ColorRole.ink)
                    FrameGlyph(isOpen ? .caretDown : .chevronRight, side: SizeRole.icon14, ink: isHovered ? ColorRole.ink2 : ColorRole.ink3)
                    Spacer(minLength: 0)
                }
                .frame(height: SizeRole.listRow)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointerCursor()
            .focusEffectDisabled()
            .onHover { isHovered = $0 }
            .accessibilityLabel("\(NumberWording.count(count)) kept, \(isOpen ? "hide" : "show") them")
            if isOpen {
                VStack(spacing: 0) { rows }
                    .padding(.horizontal, -SpaceRole.step8)
            }
        }
        .overlay(alignment: .top) { PanelHairline() }
        .padding(.top, FigureListRole.keptFootTop)
    }
}

/// A labelled code block in the panel (`.ib-lab` and `.code.ib-code`): the 12 pt `ink3` label ("Command", "Rule"), 6 under
/// it the text in monospace 12 on the window ground (`canvasSurface`), a 1 pt `hairline`, radius 10, padding 12 16. The text
/// wraps anywhere and can be selected.
struct PanelCode: View {
    let label: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: SpaceRole.step6) {
            Text(label).typeRole(.quiet).foregroundStyle(ColorRole.ink3)
            Text(verbatim: text)
                .typeRole(.mono)
                .foregroundStyle(ColorRole.ink)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, SpaceRole.step12)
                .padding(.horizontal, SpaceRole.step16)
                .background(ColorRole.canvasSurface, in: CornerRoleShape(.radius(RadiusRole.step10)))
                .overlay(CornerRoleShape(.radius(RadiusRole.step10)).strokeBorder(ColorRole.hairline, lineWidth: StrokeRole.hairline))
        }
    }
}

/// The head over a panel's pace meter (`.card-head` "Pace" with `.mt-key`, mock S106): the 13/500 title at the left, the key
/// at the right (a `meterFillHigh` swatch "Left", an `ink2` tick "Time left"), 12 `ink3`.
struct PanelPaceHead: View {
    var title = "Pace"

    var body: some View {
        HStack(spacing: SpaceRole.step6) {
            Text(title).typeRole(.bodyMedium).foregroundStyle(ColorRole.ink)
            Spacer(minLength: 0)
            Capsule().fill(ColorRole.meterFillHigh)
                .frame(width: FigureListRole.paceKeySwatchWidth, height: FigureListRole.paceMeter)
            Text("Left").typeRole(.quiet).foregroundStyle(ColorRole.ink3)
            Capsule().fill(ColorRole.ink2)
                .frame(width: FigureListRole.paceTickWidth, height: FigureListRole.paceKeyTickHeight)
                .padding(.leading, SpaceRole.step8)
            Text("Time left").typeRole(.quiet).foregroundStyle(ColorRole.ink3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): the bar is the share left, the tick the share of time left")
    }
}
