import SwiftUI

/// The tone of a tile's sub-line (mock S81, S66): only the sub-line takes it, never the figure or the label.
enum FigureTone: Hashable, Sendable {
    case plain, amber, violet, red

    var ink: Color {
        switch self {
        case .plain: ColorRole.ink3
        case .amber: ColorRole.stateAttention
        case .violet: ColorRole.suggestInk
        case .red: ColorRole.stateCritical
        }
    }
}

/// The card both tile kinds sit on: surface, 1 pt line, 14 corner, padding 12 20 (12 at the sides below 1360 wide for the
/// small tiles, mock S94; 8 20 for the hero below 700 high, S97).
private struct TileCard: ViewModifier {
    var vertical = SpaceRole.step12
    var horizontal = SpaceRole.step20
    var fill = ColorRole.groupSurface
    var edge = ColorRole.hairline
    var edgeWidth = StrokeRole.hairline

    func body(content: Content) -> some View {
        content
            .padding(.vertical, vertical)
            .padding(.horizontal, horizontal)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(fill, in: CornerRoleShape(.radius(RadiusRole.step14)))
            .overlay(CornerRoleShape(.radius(RadiusRole.step14)).strokeBorder(edge, lineWidth: edgeWidth))
    }
}

/// A stat tile that is also a list filter (Inbox's job tiles, mock S62, D47 "click"): the `list-filter` glyph at the right of
/// the label line; on, `activeJobTileFill` with a 2 pt `primaryAction` edge (`.ib-f.on`: border plus a 1 pt inset ring);
/// off and hovered, the pill hover (`hoverFill`, `hoverBorder`).
struct TileFilter {
    let isOn: Bool
    /// The tooltip and accessible hint: "Show Control only", "Showing Control only. Select again to show all".
    let help: String
    let action: () -> Void
}

/// The page's one hero figure (`heroTile`, mock D42, D45, S80 to S84): the 68 pt figure at the left (44 below 700 high), then
/// the label (14, `ink`), the unit (12, `ink3`) and the sub-line (12, `ink3`, or its tone). No icon, no selected look. While a
/// scan runs (`value` nil) the figure is a pending block, so the row keeps its height (S83).
struct HeroFigureTile: View {
    let value: String?
    let label: String
    let unit: String
    let sub: String
    var tone: FigureTone = .plain
    /// Below 700 high: the 44 pt figure, padding 8 20, a 16 gap (mock S97).
    /// Every text line is one line with an ellipsis, so the spanning row below 1100 wide cuts it (mock S95).
    var short = false

    var body: some View {
        HStack(alignment: .top, spacing: short ? FigureListRole.heroGapCompact : FigureListRole.heroGap) {
            figure
            VStack(alignment: .leading, spacing: SpaceRole.step4) {
                line(label, role: .pageText, ink: ColorRole.ink, height: FigureListRole.tileLabelLine)
                line(unit, role: .quiet, ink: ColorRole.ink3, height: FigureListRole.tileFigureLine)
                line(sub, role: .quiet, ink: tone.ink, height: FigureListRole.tileSubLine)
            }
            .frame(minWidth: 0, alignment: .leading)
        }
        .modifier(TileCard(vertical: short ? SpaceRole.step8 : SpaceRole.step12))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var figure: some View {
        let role: TypeRole = short ? .heroCompact : .hero
        if let value {
            FigureText(value, role: role)
                .foregroundStyle(ColorRole.ink)
                .lineLimit(1)
                .fixedSize()
        } else {
            CornerRoleShape(.radius(FigureListRole.heroPendingCorner))
                .fill(ColorRole.raisedSurface)
                .frame(width: FigureListRole.heroPendingWidth, height: FigureListRole.heroPendingHeight)
                .frame(height: role.lineHeight)
                .accessibilityLabel("Counting")
        }
    }

    private func line(_ text: String, role: TypeRole, ink: Color, height: CGFloat) -> some View {
        Text(text)
            .typeRole(role)
            .foregroundStyle(ink)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(height: height, alignment: .leading)
    }
}

/// A small stat tile (`tileB`, mock D42): label 12 `ink2` after a 16 pt `ink3` icon; the 17 pt figure and its 12 pt `ink3`
/// unit on one baseline, 8 apart; a 12 pt sub-line in `ink3` or its tone. Label and sub-line cut with an ellipsis (S82).
/// `value` nil draws the pending block. `compactSides` pads 12 at the sides (below 1360 wide, S94); `hidesSub` drops the
/// sub-line (below 700 high, S97).
struct StatFigureTile: View {
    let icon: FrameIcon
    let label: String
    let value: String?
    let unit: String
    let sub: String
    var tone: FigureTone = .plain
    var compactSides = false
    var hidesSub = false
    /// The tile filters the list (Inbox): the whole tile is the button.
    var filter: TileFilter?

    @Environment(\.specimenInteraction) private var specimen
    @State private var isHovered = false

    var body: some View {
        if let filter {
            Button(action: filter.action) { tile(filter) }
                .buttonStyle(.plain)
                .pointerCursor()
                .focusEffectDisabled()
                .onHover { isHovered = $0 }
                .help(filter.help)
                .accessibilityAddTraits(filter.isOn ? [.isButton, .isSelected] : .isButton)
                .accessibilityHint(filter.help)
        } else {
            tile(nil)
        }
    }

    private func card(_ filter: TileFilter?) -> TileCard {
        let horizontal = compactSides ? SpaceRole.step12 : SpaceRole.step20
        guard let filter else { return TileCard(horizontal: horizontal) }
        if filter.isOn {
            return TileCard(horizontal: horizontal, fill: ColorRole.activeJobTileFill, edge: ColorRole.primaryAction,
                            edgeWidth: FigureListRole.activeTileEdge)
        }
        let lit = isHovered || specimen.contains(.hover)
        return TileCard(horizontal: horizontal, fill: lit ? ColorRole.hoverFill : ColorRole.groupSurface,
                        edge: lit ? ColorRole.hoverBorder : ColorRole.hairline)
    }

    private func tile(_ filter: TileFilter?) -> some View {
        VStack(alignment: .leading, spacing: SpaceRole.step4) {
            HStack(spacing: SpaceRole.step8) {
                FrameGlyph(icon, side: SizeRole.icon16, ink: ColorRole.ink3)
                Text(label).typeRole(.quiet).foregroundStyle(ColorRole.ink2).lineLimit(1).truncationMode(.tail)
                if let filter {
                    Spacer(minLength: 0)
                    FrameGlyph(.listFilter, side: FigureListRole.tileFilterGlyph, ink: filter.isOn ? ColorRole.ink : ColorRole.ink3)
                        .accessibilityHidden(true)
                }
            }
            .frame(height: FigureListRole.tileLabelLine)
            HStack(alignment: .firstTextBaseline, spacing: SpaceRole.step8) {
                if let value {
                    FigureText(value, role: .panelFigure).foregroundStyle(ColorRole.ink).lineLimit(1).fixedSize()
                } else {
                    CornerRoleShape(.radius(FigureListRole.statPendingCorner))
                        .fill(ColorRole.raisedSurface)
                        .frame(width: FigureListRole.statPendingWidth, height: FigureListRole.statPendingHeight)
                        .accessibilityLabel("Counting")
                }
                if !unit.isEmpty {
                    Text(unit).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1)
                }
            }
            .frame(height: FigureListRole.tileFigureLine)
            if !hidesSub {
                Text(sub).typeRole(.quiet).foregroundStyle(tone.ink).lineLimit(1).truncationMode(.tail)
                    .frame(height: FigureListRole.tileSubLine)
            }
        }
        .modifier(card(filter))
        .accessibilityElement(children: .combine)
    }
}

/// How wide the hero row's hero is (mock D45, S93, S95).
enum HeroRowForm: Hashable, Sendable {
    /// The hero as wide as the list column.
    case listColumn(CGFloat)
    /// Hero 2fr, three tiles 1fr.
    case spanning

    /// The form at a window width (`FrameRole` steps).
    static func at(windowWidth: CGFloat) -> HeroRowForm {
        windowWidth < FrameRole.sheetBelowWidth ? .spanning : .listColumn(FrameRole.listColumn(windowWidth: windowWidth))
    }
}

/// The hero row (`heroRow`, mock D45, S79): the hero plus exactly three stat tiles, 16 apart, all one height. The hero is as
/// wide as the list column (584, 520 below 1360 wide) and the three share the rest; below 1100 wide the hero takes 2fr and
/// each tile 1fr (S95).
struct HeroTileRow<Hero: View, First: View, Second: View, Third: View>: View {
    let form: HeroRowForm
    let hero: Hero
    let first: First
    let second: Second
    let third: Third

    init(form: HeroRowForm, @ViewBuilder hero: () -> Hero, @ViewBuilder first: () -> First, @ViewBuilder second: () -> Second,
         @ViewBuilder third: () -> Third) {
        self.form = form
        self.hero = hero()
        self.first = first()
        self.second = second()
        self.third = third()
    }

    var body: some View {
        HeroRowLayout(form: form) {
            hero
            first
            second
            third
        }
    }
}

/// The widths of the hero row's four columns (pure, so the tests read them): the hero first, then three equal tiles.
enum HeroRowWidths {
    static func columns(total: CGFloat, heroWidth: CGFloat?) -> [CGFloat] {
        let gaps = 3 * FrameRole.splitGap
        if let heroWidth {
            let tile = max(0, (total - heroWidth - gaps) / 3)
            return [heroWidth, tile, tile, tile]
        }
        let unit = max(0, (total - gaps) / (FigureListRole.heroSpanningShare + 3))
        return [unit * FigureListRole.heroSpanningShare, unit, unit, unit]
    }
}

private struct HeroRowLayout: Layout {
    let form: HeroRowForm

    private func widths(_ total: CGFloat) -> [CGFloat] {
        switch form {
        case .listColumn(let hero): HeroRowWidths.columns(total: total, heroWidth: hero)
        case .spanning: HeroRowWidths.columns(total: total, heroWidth: nil)
        }
    }

    private func height(_ subviews: Subviews, widths: [CGFloat]) -> CGFloat {
        zip(subviews, widths).map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }.max() ?? 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let total = proposal.width ?? 0
        return CGSize(width: total, height: height(subviews, widths: widths(total)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let columns = widths(bounds.width)
        let rowHeight = height(subviews, widths: columns)
        var x = bounds.minX
        for (subview, width) in zip(subviews, columns) {
            subview.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: rowHeight))
            x += width + FrameRole.splitGap
        }
    }
}
