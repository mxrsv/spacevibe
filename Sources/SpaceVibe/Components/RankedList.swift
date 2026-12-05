import SwiftUI

// The dark mock's list parts (`ol.all`, `rowAll`, `li.grp`, `.all-card`; mock D14 O1, O6, S19, S20, S32, S37, S47, D47): one
// row surface every page fills with its own columns, the ranked columns of Skills and Subagents, the group head and the card
// the list scrolls in.

/// How a row is lit, for the parts inside it: the rank tile and the meters change on a selected row, and a pace tick's halo
/// takes the row's fill. `ListRowSurface` sets it.
struct ListRowLight: Equatable {
    /// Selected or ticked: `raisedSurface` fill, names at 500.
    var isSelected = false
    /// The row's fill (`groupSurface` at rest, `hoverFill` hovered, `raisedSurface` selected), for halos.
    var fill: Color = ColorRole.groupSurface
}

private struct ListRowLightKey: EnvironmentKey {
    static let defaultValue = ListRowLight()
}

/// The window is compact (`system.md` section 6: below 1360 wide or below 700 high). The frame sets it on its main column;
/// a list card that scrolls its rows then draws the 28 pt bottom fade (mock S98).
private struct CompactWindowKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var listRowLight: ListRowLight {
        get { self[ListRowLightKey.self] }
        set { self[ListRowLightKey.self] = newValue }
    }

    var isCompactWindow: Bool {
        get { self[CompactWindowKey.self] }
        set { self[CompactWindowKey.self] = newValue }
    }
}

/// Whether a row draws its hairline above (`li + li{box-shadow:0 -1px 0 --line}`): never the first row of a list or a
/// group, never a lit row (hovered, focused, selected), never the row under a lit one.
enum RowHairline {
    static func above(isFirst: Bool, isLit: Bool, previousIsLit: Bool) -> Bool {
        !isFirst && !isLit && !previousIsLit
    }
}

/// A row's selection: none, selected (the inset `primaryAction` ring, mock D14 O1), or ticked in select mode (the selected
/// look without the ring, S32).
enum ListRowSelection: Hashable, Sendable {
    case none, selected, ticked

    var isLit: Bool { self != .none }
}

/// The checkbox of select mode (`.cb`): 16 x 16, 4 corner, a 1.5 `checkboxOutline` edge; checked: `primaryAction` fill and a
/// white check; disabled (a plugin item, S32) at the disabled opacity.
struct RowCheckbox: View {
    let label: String
    let isChecked: Bool
    var isDisabled = false
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            ZStack {
                CornerRoleShape(.radius(RadiusRole.step4))
                    .fill(isChecked ? ColorRole.primaryAction : .clear)
                CornerRoleShape(.radius(RadiusRole.step4))
                    .strokeBorder(isChecked ? ColorRole.primaryAction : ColorRole.checkboxOutline, lineWidth: FigureListRole.checkboxEdge)
                if isChecked { FrameGlyph(.check, side: SizeRole.icon12, ink: ColorRole.onPrimaryAction) }
            }
            .frame(width: SizeRole.checkboxSide, height: SizeRole.checkboxSide)
            .frame(width: FigureListRole.checkboxColumn, height: SizeRole.listRow)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .disabled(isDisabled)
        .opacity(isDisabled ? OpacityRole.disabled : 1)
        .accessibilityLabel(label)
        .accessibilityValue(isChecked ? "Checked" : "Not checked")
        .accessibilityAddTraits(.isToggle)
    }
}

/// One list row on any page (`ol.all > li`): a fixed 40 (56 for the two-line Limits row), padding 0 8, 8 corner, 13 pt.
/// The row's columns are the page's (`content`); select mode puts an 18 pt checkbox column first, 12 before them. Lit looks:
/// hover or keyboard focus `hoverFill`; selected or ticked `raisedSurface`, selected with the 1 pt inset `primaryAction` ring;
/// disabled at the disabled opacity. The hairline above is drawn when `hairlineAbove` (`RowHairline.above`) and the row is not
/// lit. The highlight reaches 8 past the column the text starts in, so the list's column sits 12 inside its card's edge
/// (`ListCard` does this).
struct ListRowSurface<Content: View>: View {
    enum Height: Hashable, Sendable {
        case single, twoLine

        var points: CGFloat { self == .single ? SizeRole.listRow : SizeRole.limitsRowHeight }
    }

    /// Select mode's checkbox for this row.
    struct Tick {
        let isChecked: Bool
        var isDisabled = false
        /// The row cannot be ticked at all (an ended session, notshown.md): no box, its column kept so the text edges line up.
        var isHidden = false
        let toggle: () -> Void
    }

    var height: Height = .single
    var selection: ListRowSelection = .none
    var isDisabled = false
    var hairlineAbove = true
    var tick: Tick?
    var label: String
    let action: () -> Void
    let content: Content

    @Environment(\.specimenInteraction) private var specimen
    @State private var isHovered = false

    init(_ label: String, height: Height = .single, selection: ListRowSelection = .none, isDisabled: Bool = false,
         hairlineAbove: Bool = true, tick: Tick? = nil, action: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.label = label
        self.height = height
        self.selection = selection
        self.isDisabled = isDisabled
        self.hairlineAbove = hairlineAbove
        self.tick = tick
        self.action = action
        self.content = content()
    }

    private var isHoverLit: Bool {
        !isDisabled && selection == .none && (isHovered || specimen.contains(.hover) || specimen.contains(.focus))
    }

    private var fill: Color {
        if selection.isLit { return ColorRole.raisedSurface }
        return isHoverLit ? ColorRole.hoverFill : ColorRole.groupSurface
    }

    var body: some View {
        HStack(spacing: SpaceRole.step12) {
            if let tick {
                if tick.isHidden {
                    Color.clear.frame(width: FigureListRole.checkboxColumn, height: SizeRole.listRow).accessibilityHidden(true)
                } else {
                    RowCheckbox(label: label, isChecked: tick.isChecked, isDisabled: tick.isDisabled, toggle: tick.toggle)
                }
            }
            content
        }
        .padding(.horizontal, SpaceRole.step8)
        .frame(height: height.points)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill, in: CornerRoleShape(.radius(RadiusRole.step8)))
        .overlay {
            if selection == .selected {
                CornerRoleShape(.radius(RadiusRole.step8)).strokeBorder(ColorRole.primaryAction, lineWidth: StrokeRole.hairline)
            }
        }
        .overlay(alignment: .top) {
            if hairlineAbove && !selection.isLit && !isHoverLit {
                Rectangle().fill(ColorRole.hairline).frame(height: StrokeRole.hairline).offset(y: -StrokeRole.hairline)
            }
        }
        .environment(\.listRowLight, ListRowLight(isSelected: selection.isLit, fill: fill))
        .opacity(isDisabled ? OpacityRole.disabled : 1)
        .contentShape(Rectangle())
        .onTapGesture { if !isDisabled { action() } }
        .pointerCursor()
        .onHover { isHovered = $0 }
        .help(label)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selection.isLit ? [.isButton, .isSelected] : .isButton)
    }
}

/// The rank tile (`.num`): 24 x 24, 6 corner, 12 pt 500 figures. Ranks 1 to 3 wear gold, silver and bronze (mock D8, D47),
/// 4 and up `raisedSurface` with `ink2` (`selectedRowTileFill` on a selected row); an unranked item has an empty tile.
struct RankTile: View {
    enum Medal: Hashable, Sendable {
        case gold, silver, bronze, plain, unranked

        /// Only used items are ranked (mock S23); ranks 1 to 3 are medals.
        static func forRank(_ rank: Int?) -> Medal {
            guard let rank, rank > 0 else { return .unranked }
            switch rank {
            case 1: return .gold
            case 2: return .silver
            case 3: return .bronze
            default: return .plain
            }
        }

        var isMedal: Bool { self == .gold || self == .silver || self == .bronze }

        // `base.css` paints a medal tile with the light colour and writes the number in the dark one
        // (`.num.r1{background:#E6D584;color:#2A1E02}`); the roles carry the pair as "Ink" (light) and "Fill" (dark).
        func fill(selected: Bool) -> Color {
            switch self {
            case .gold: ColorRole.rankGoldInk
            case .silver: ColorRole.rankSilverInk
            case .bronze: ColorRole.rankBronzeInk
            case .plain: selected ? ColorRole.selectedRowTileFill : ColorRole.raisedSurface
            case .unranked: .clear
            }
        }

        var ink: Color {
            switch self {
            case .gold: ColorRole.rankGoldFill
            case .silver: ColorRole.rankSilverFill
            case .bronze: ColorRole.rankBronzeFill
            case .plain, .unranked: ColorRole.ink2
            }
        }
    }

    let rank: Int?

    @Environment(\.listRowLight) private var light

    var body: some View {
        let medal = Medal.forRank(rank)
        ZStack {
            CornerRoleShape(.radius(RadiusRole.step6)).fill(medal.fill(selected: light.isSelected))
            if let rank, medal != .unranked {
                FigureText(String(rank), role: .quietMedium).foregroundStyle(medal.ink)
            }
        }
        .frame(width: SizeRole.badgeHeight, height: SizeRole.badgeHeight)
        .frame(width: FigureListRole.rankColumn, alignment: .leading)
        .accessibilityLabel(rank.map { "Rank \($0)" } ?? "")
    }
}

/// A row's usage meter (`.r-bar`): 6 high, a capsule; track `raisedSurface` (`selectedRowTileFill` on a selected row), fill
/// the share of the track, `meterFillHigh` for the top three by rank class (mock S69) else `meterFill` (D43). An idle item
/// (`share` nil) draws no bar.
struct UsageMeter: View {
    let share: Double?
    var isHigh = false

    @Environment(\.listRowLight) private var light

    var body: some View {
        GeometryReader { proxy in
            if let share {
                ZStack(alignment: .leading) {
                    Capsule().fill(light.isSelected ? ColorRole.selectedRowTileFill : ColorRole.raisedSurface)
                    Capsule().fill(isHigh ? ColorRole.meterFillHigh : ColorRole.meterFill)
                        .frame(width: proxy.size.width * UsageShare.clamped(share))
                }
            }
        }
        .frame(height: FigureListRole.rowMeter)
        .accessibilityHidden(true)
    }
}

/// A ranked item's usage, and what its row shows (mock S19): used (a rank, a bar, the count), idle (0: name and count in
/// `ink3` at 400, no bar), unknown ("–", read like idle).
enum UsageShare {
    case used(Int)
    case idle
    case unknown

    init(count: Int?) {
        switch count {
        case .none: self = .unknown
        case .some(let value) where value <= 0: self = .idle
        case .some(let value): self = .used(value)
        }
    }

    var isIdle: Bool {
        if case .used = self { return false }
        return true
    }

    /// The number column: the count, "0", or "–" for unknown.
    var figure: String {
        switch self {
        case .used(let value): String(value)
        case .idle: "0"
        case .unknown: "–"
        }
    }

    /// The bar's share of the track against the list's largest count; nil (no bar) when idle or unknown.
    func share(of largest: Int) -> Double? {
        guard case .used(let value) = self, largest > 0 else { return nil }
        return Self.clamped(Double(value) / Double(largest))
    }

    static func clamped(_ share: Double) -> Double { min(1, max(0, share.isFinite ? share : 0)) }
}

/// The ranked columns of Skills and Subagents (`rowAll`): rank tile 26 | name with an optional 13 pt marker (lock, clock) |
/// the agent strip | the 84 pt meter | the count, right-aligned in 30, 500 tabular. Put it inside a `ListRowSurface`.
struct RankedRowColumns<Strip: View>: View {
    let rank: Int?
    let name: String
    var marker: FrameIcon?
    var markerHelp = ""
    let usage: UsageShare
    let largest: Int
    let strip: Strip

    @Environment(\.listRowLight) private var light

    init(rank: Int?, name: String, marker: FrameIcon? = nil, markerHelp: String = "", usage: UsageShare, largest: Int,
         @ViewBuilder strip: () -> Strip) {
        self.rank = rank
        self.name = name
        self.marker = marker
        self.markerHelp = markerHelp
        self.usage = usage
        self.largest = largest
        self.strip = strip()
    }

    var body: some View {
        let idle = usage.isIdle
        HStack(spacing: SpaceRole.step12) {
            RankTile(rank: idle ? nil : rank)
            HStack(spacing: SpaceRole.step6) {
                Text(name)
                    .typeRole(light.isSelected && !idle ? .bodyMedium : .bodyText)
                    .foregroundStyle(idle ? ColorRole.ink3 : ColorRole.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if let marker {
                    FrameGlyph(marker, side: FigureListRole.markerIcon, ink: ColorRole.ink3, label: markerHelp.isEmpty ? nil : markerHelp)
                        .help(markerHelp)
                        .fixedSize()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            strip
            UsageMeter(share: usage.share(of: largest), isHigh: RankTile.Medal.forRank(rank).isMedal)
                .frame(width: FigureListRole.meterColumn)
            FigureText(usage.figure, role: idle ? .bodyText : .bodyMedium)
                .foregroundStyle(idle ? ColorRole.ink3 : ColorRole.ink)
                .lineLimit(1)
                .frame(width: FigureListRole.numberColumn, alignment: .trailing)
                .help(usage.figure == "–" ? "Sessions not known" : "")
        }
    }
}

/// A list group head (`li.grp`, mock S104): 36 high (32 when first), a 15 pt 500 title that outranks its rows (D41), its count
/// at 13 pt `ink2`, then at the right a caption, a total or a small button. An optional leading glyph or agent tile.
struct ListGroupHead<Lead: View, Trail: View>: View {
    let title: String
    var count: String?
    var isFirst = false
    let lead: Lead
    let trail: Trail

    init(_ title: String, count: String? = nil, isFirst: Bool = false, @ViewBuilder lead: () -> Lead,
         @ViewBuilder trail: () -> Trail) {
        self.title = title
        self.count = count
        self.isFirst = isFirst
        self.lead = lead()
        self.trail = trail()
    }

    var body: some View {
        HStack(spacing: SpaceRole.step8) {
            lead
            Text(title).typeRole(.leadText).foregroundStyle(ColorRole.ink).lineLimit(1)
            if let count { FigureText(count, role: .bodyText).foregroundStyle(ColorRole.ink2).lineLimit(1) }
            Spacer(minLength: 0)
            trail
        }
        .padding(.top, isFirst ? SpaceRole.step2 : SpaceRole.step4)
        .padding(.bottom, SpaceRole.step4)
        .padding(.horizontal, SpaceRole.step8)
        .frame(height: isFirst ? FigureListRole.groupHeadFirstHeight : FigureListRole.groupHeadHeight)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

extension ListGroupHead where Lead == EmptyView {
    init(_ title: String, count: String? = nil, isFirst: Bool = false, @ViewBuilder trail: () -> Trail) {
        self.init(title, count: count, isFirst: isFirst, lead: { EmptyView() }, trail: trail)
    }
}

/// The right end of a group head: a 12 pt `ink3` caption (`.g-r`) or a 13 pt 500 total (`.g-tot`).
struct GroupHeadNote: View {
    enum Kind { case caption, total }

    let text: String
    var kind: Kind = .caption

    var body: some View {
        FigureText(text, role: kind == .total ? .bodyMedium : .quiet)
            .foregroundStyle(kind == .total ? ColorRole.ink : ColorRole.ink3)
            .lineLimit(1)
    }
}

/// The list card (`.all-card`): `groupSurface`, a 1 pt `hairline`, 14 corner, the 20 side inset (mock D47), a card head
/// (13 pt 500 title at the left, 12 pt `ink3` caption at the right) and the rows, which scroll inside the card (D14 O6). The
/// rows' column sits 12 in, so a row's highlight bleeds 8 past the text edge. In a compact window (`isCompactWindow`) a card
/// that scrolls its rows draws the 28 pt bottom fade (S98; a card that hugs its rows has none, as the mock's `.fit`). `banner` sits over the card head (the stale banner, mock S75); `foot` under the rows, pinned to the
/// card's bottom (the reading foot, S73).
///
/// - `headTrailing`: a view where the caption goes, on the title's baseline (Limits' meter key).
/// - `headControl`: a control at the right of the head instead of the caption (Inbox's agent dropdown, S62); the head then
///   centres its parts on the control.
/// - `headLeading`: a view in place of the title (Activity's Sessions and Failures pills); the head then centres its parts.
/// - `hugsRows`: the card is as tall as its rows while they fit and scrolls inside only when they do not (mock L4, Inbox's
///   clear state `.ib-clear .all-card`).
/// - A card with no title and nothing at the head's right has no head (Inbox's clear state, `.ib-quiet`).
struct ListCard<Rows: View, Banner: View, Foot: View>: View {
    let title: String
    var caption = ""
    let rows: Rows
    let banner: Banner
    let foot: Foot
    private var trailing: AnyView?
    private var trailingIsControl = false
    private var leading: AnyView?
    private var hugs = false
    @Environment(\.isCompactWindow) private var isCompactWindow

    /// The card head's right end is `view` instead of the caption.
    func headTrailing<V: View>(@ViewBuilder _ view: () -> V) -> ListCard {
        var copy = self
        copy.trailing = AnyView(view())
        copy.trailingIsControl = false
        return copy
    }

    /// The card head's right end is a control, and the head centres on it.
    func headControl<V: View>(@ViewBuilder _ view: () -> V) -> ListCard {
        var copy = self
        copy.trailing = AnyView(view())
        copy.trailingIsControl = true
        return copy
    }

    /// The card head's left end is `view` instead of the title, and the head centres on it.
    func headLeading<V: View>(@ViewBuilder _ view: () -> V) -> ListCard {
        var copy = self
        copy.leading = AnyView(view())
        return copy
    }

    /// The card is as tall as its rows while they fit.
    func hugsRows() -> ListCard {
        var copy = self
        copy.hugs = true
        return copy
    }

    init(_ title: String, caption: String = "", @ViewBuilder rows: () -> Rows, @ViewBuilder banner: () -> Banner,
         @ViewBuilder foot: () -> Foot) {
        self.title = title
        self.caption = caption
        self.rows = rows()
        self.banner = banner()
        self.foot = foot()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            banner.padding(.horizontal, SpaceRole.step20)
            if !title.isEmpty || trailing != nil || leading != nil { head }
            Group {
                if hugs {
                    // The hidden copy only measures the rows at the card's width; the scroll view draws them.
                    HuggingRowsLayout {
                        rowStack.hidden().accessibilityHidden(true).allowsHitTesting(false)
                        SpaceVibeScrollView { rowStack }
                    }
                } else {
                    SpaceVibeScrollView { rowStack }
                }
            }
            .overlay(alignment: .bottom) {
                if isCompactWindow && !hugs {
                    LinearGradient(colors: [ColorRole.groupSurface.opacity(0), ColorRole.groupSurface], startPoint: .top, endPoint: .bottom)
                        .frame(height: FigureListRole.listFade)
                        .allowsHitTesting(false)
                }
            }
            foot.padding(.horizontal, SpaceRole.step20)
        }
        .padding(.top, SpaceRole.step12)
        .padding(.bottom, SpaceRole.step8)
        .background(ColorRole.groupSurface, in: CornerRoleShape(.radius(RadiusRole.step14)))
        .overlay(CornerRoleShape(.radius(RadiusRole.step14)).strokeBorder(ColorRole.hairline, lineWidth: StrokeRole.hairline))
        .clipShape(CornerRoleShape(.radius(RadiusRole.step14)))
    }

    private var head: some View {
        let centred = trailingIsControl || leading != nil
        return HStack(alignment: centred ? .center : .firstTextBaseline, spacing: SpaceRole.step12) {
            if let leading {
                leading
            } else {
                Text(title).typeRole(.bodyMedium).foregroundStyle(ColorRole.ink).lineLimit(1)
            }
            Spacer(minLength: 0)
            if let trailing {
                trailing
            } else if !caption.isEmpty {
                FigureText(caption, role: .quiet).foregroundStyle(ColorRole.ink3).lineLimit(1)
            }
        }
        .padding(.horizontal, SpaceRole.step20)
        .padding(.bottom, centred ? SpaceRole.step6 : SpaceRole.step8)
    }

    private var rowStack: some View {
        VStack(spacing: 0) { rows }
            .padding(.horizontal, SpaceRole.step12)
    }
}

/// `ListCard.hugsRows`: two subviews, the rows to measure and the scroll view that draws them. The height is the rows' own
/// height at the offered width, capped by the height offered, so the card hugs short lists and scrolls long ones.
private struct HuggingRowsLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let rows = subviews.first else { return .zero }
        let width = proposal.width
        let natural = rows.sizeThatFits(ProposedViewSize(width: width, height: nil))
        let height = proposal.height.map { min($0, natural.height) } ?? natural.height
        return CGSize(width: width ?? natural.width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
        }
    }
}

extension ListCard where Banner == EmptyView, Foot == EmptyView {
    init(_ title: String, caption: String = "", @ViewBuilder rows: () -> Rows) {
        self.init(title, caption: caption, rows: rows, banner: { EmptyView() }, foot: { EmptyView() })
    }
}

extension ListCard where Foot == EmptyView {
    init(_ title: String, caption: String = "", @ViewBuilder rows: () -> Rows, @ViewBuilder banner: () -> Banner) {
        self.init(title, caption: caption, rows: rows, banner: banner, foot: { EmptyView() })
    }
}

extension ListCard where Banner == EmptyView {
    init(_ title: String, caption: String = "", @ViewBuilder rows: () -> Rows, @ViewBuilder foot: () -> Foot) {
        self.init(title, caption: caption, rows: rows, banner: { EmptyView() }, foot: foot)
    }
}
