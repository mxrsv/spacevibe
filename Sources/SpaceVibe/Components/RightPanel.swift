import SwiftUI

/// The right panel of the dark mock (`panel()` → `aside.rail.one > section.card`; system.md section 3 "Right panel"; PT-R2):
/// one card on the group surface, 1 pt `hairline` edge, radius 14, a 20 pt side inset. Each top-level view of `sections` is
/// one section (`.sec`): 12 above and below, the first 16 above, a 1 pt hairline between two sections; wrap several views in
/// a `VStack` to keep them in one section. `actions` (usually a `PanelActionGroup`) is pinned to the card's bottom.
///
/// - `scrolls`: the compact window's panel (mock S98): the sections scroll inside the card, the action group stays put.
/// - `isSheet`: the panel as a sheet from the right below 1100 wide (mock S96): `controlBorder` edge and the overlay
///   shadow. `PanelSheet` places it over the split with the scrim.
///
/// A pure view: it knows no page, store or selection; the screen hands it the parts.
struct RightPanel<Sections: View, Actions: View>: View {
    var scrolls = false
    var isSheet = false
    private let hasActions: Bool
    private let sections: Sections
    private let actions: Actions

    init(scrolls: Bool = false, isSheet: Bool = false, @ViewBuilder sections: () -> Sections, @ViewBuilder actions: () -> Actions) {
        self.scrolls = scrolls
        self.isSheet = isSheet
        self.sections = sections()
        self.actions = actions()
        hasActions = true
    }

    var body: some View {
        VStack(spacing: 0) {
            if scrolls {
                SpaceVibeScrollView { sectionStack }
                    .scrollIndicators(.automatic)
            } else {
                sectionStack
                Spacer(minLength: 0)
            }
            if hasActions {
                actions.padding(.horizontal, PanelRole.sideInset)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .edgedCard(fill: ColorRole.groupSurface, edge: isSheet ? ColorRole.controlBorder : ColorRole.hairline, radius: RadiusRole.step14)
        .shadow(color: isSheet ? ColorRole.menuCardShadow : .clear, radius: OverlayRole.shadowRadius, y: OverlayRole.shadowY)
    }

    private var sectionStack: some View {
        Group(subviews: sections) { subviews in
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(subviews.enumerated()), id: \.offset) { index, subview in
                    subview
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, index == 0 ? PanelRole.firstSectionTop : PanelRole.sectionPadding)
                        .padding(.bottom, PanelRole.sectionPadding)
                        .overlay(alignment: .top) {
                            if index > 0 { PanelHairline() }
                        }
                }
            }
            .padding(.horizontal, PanelRole.sideInset)
        }
    }
}

extension RightPanel where Actions == EmptyView {
    /// A panel with no action group (the idle task lists, a scanning panel).
    init(scrolls: Bool = false, isSheet: Bool = false, @ViewBuilder sections: () -> Sections) {
        self.scrolls = scrolls
        self.isSheet = isSheet
        self.sections = sections()
        actions = EmptyView()
        hasActions = false
    }
}

/// The 1 pt `hairline` between sections, rows and above the action group.
struct PanelHairline: View {
    var body: some View {
        Rectangle()
            .fill(ColorRole.hairline)
            .frame(height: StrokeRole.hairline)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}

/// The action group at the panel's bottom (`.sec.actions`, mock D10, S29): a top hairline, 12 above and below, text buttons
/// at the leading edge (the first filled only when it is the page's recommended action), a spacer, icon buttons at the
/// trailing edge, all 6 apart. It paints the group surface so it can stay over scrolled sections (mock S98).
struct PanelActionGroup<Leading: View, Trailing: View>: View {
    private let leading: Leading
    private let trailing: Trailing

    init(@ViewBuilder leading: () -> Leading, @ViewBuilder trailing: () -> Trailing) {
        self.leading = leading()
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: PanelRole.actionGap) {
            leading
            Spacer(minLength: 0)
            trailing
        }
        .padding(.vertical, PanelRole.sectionPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { PanelHairline() }
        .background(ColorRole.groupSurface)
    }
}

extension PanelActionGroup where Trailing == EmptyView {
    /// Text buttons only (the removal review: Remove N Folders, Cancel).
    init(@ViewBuilder leading: () -> Leading) {
        self.leading = leading()
        trailing = EmptyView()
    }
}

/// The panel's title section (`titleSec()` with `kindify`, mock D13, D14 O2): the 24 pt kind tile with the page icon, the
/// title at 17/500 that wraps (monospace 14 for a command or a pattern), an optional rank tile, the close `×` when one item
/// is selected, then the sub-line at 13 `ink2`.
struct PanelTitleSection<Rank: View>: View {
    let icon: FrameIcon?
    let title: String
    var isCode = false
    var subLine: String?
    var close: (() -> Void)?
    /// The most lines the title wraps to before an ellipsis (a session title: 3, a command: 2); nil for no limit.
    var titleLines: Int?
    private let rank: Rank

    init(icon: FrameIcon?, title: String, isCode: Bool = false, subLine: String? = nil, close: (() -> Void)? = nil,
         titleLines: Int? = nil, @ViewBuilder rank: () -> Rank) {
        self.icon = icon
        self.title = title
        self.isCode = isCode
        self.subLine = subLine
        self.close = close
        self.titleLines = titleLines
        self.rank = rank()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PanelRole.subLineGap) {
            HStack(alignment: .top, spacing: PanelRole.titleGap) {
                if let icon {
                    FrameGlyph(icon, side: SizeRole.icon16, ink: ColorRole.ink2)
                        .frame(width: PanelRole.kindTileSide, height: PanelRole.kindTileSide)
                        .background(RoundedRectangle(cornerRadius: RadiusRole.step8).fill(ColorRole.raisedSurface))
                        .accessibilityHidden(true)
                }
                Text(title)
                    .typeRole(isCode ? .panelTitleMono : .panelFigure)
                    .foregroundStyle(ColorRole.ink)
                    .lineLimit(titleLines)
                    .truncationMode(.tail)
                    .fixedSize(horizontal: false, vertical: true)
                    .help(titleLines == nil ? "" : title)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                rank
                if let close {
                    Button(action: close) {
                        FrameGlyph(.x, side: SizeRole.icon16, ink: ColorRole.ink3)
                            .frame(width: PanelRole.closeSide, height: PanelRole.closeSide)
                            .contentShape(RoundedRectangle(cornerRadius: RadiusRole.step8))
                    }
                    .buttonStyle(.plain)
                    .pointerCursor()
                    .padding(.trailing, -PanelRole.closePull)
                    .accessibilityLabel("Close")
                }
            }
            if let subLine {
                Text(subLine)
                    .typeRole(.bodyText)
                    .foregroundStyle(ColorRole.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

extension PanelTitleSection where Rank == EmptyView {
    init(icon: FrameIcon?, title: String, isCode: Bool = false, subLine: String? = nil, close: (() -> Void)? = nil,
         titleLines: Int? = nil) {
        self.init(icon: icon, title: title, isCode: isCode, subLine: subLine, close: close, titleLines: titleLines) { EmptyView() }
    }
}

/// The description (`.prose.flush`): 13 on a 1.55 line, `ink2`, at most about 62 characters a line. Only drawn when a
/// description exists.
struct PanelProse: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .typeRole(.panelProse)
            .foregroundStyle(ColorRole.ink2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: PanelRole.proseMaxWidth, alignment: .leading)
    }
}

/// One figure of the stats row: its label, the figure and its unit ("Sessions · last 24 days", "67", "sessions"). `tone`:
/// `critical` draws the figure in `stateCritical` (a Hook's errors, `.hk-red`); `unmeasured` draws a word in its place
/// ("unmeasurable") at 15 regular `ink3` (`.hk-um`), never a made-up 0.
struct PanelStat: Hashable, Sendable {
    enum Tone: Hashable, Sendable { case plain, critical, unmeasured }

    let label: String
    let figure: String
    let unit: String
    var tone: Tone = .plain
}

/// The panel's stats row (`.stats`, mock D42, S3): 2 or 3 figures side by side, each a 12 `ink3` label over a 17/500 tabular
/// figure and its 12 `ink3` unit, divided by a 1 pt hairline and 20 of padding.
struct PanelStatsRow: View {
    let stats: [PanelStat]

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(stats.enumerated()), id: \.offset) { index, stat in
                VStack(alignment: .leading, spacing: PanelRole.statLabelGap) {
                    Text(stat.label)
                        .typeRole(.quiet)
                        .foregroundStyle(ColorRole.ink3)
                        .lineLimit(1)
                    HStack(alignment: .firstTextBaseline, spacing: PanelRole.statUnitGap) {
                        if stat.tone == .unmeasured {
                            Text(stat.figure)
                                .typeRole(.heroUnit)
                                .foregroundStyle(ColorRole.ink3)
                                .lineLimit(1)
                                .frame(height: TypeRole.panelFigure.lineHeight)
                        } else {
                            FigureText(stat.figure, role: .panelFigure)
                                .foregroundStyle(stat.tone == .critical ? ColorRole.stateCritical : ColorRole.ink)
                        }
                        if !stat.unit.isEmpty {
                            Text(stat.unit)
                                .typeRole(.quiet)
                                .foregroundStyle(ColorRole.ink3)
                                .lineLimit(1)
                        }
                    }
                }
                .padding(.leading, index == 0 ? 0 : PanelRole.statDividerPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .leading) {
                    if index > 0 {
                        Rectangle().fill(ColorRole.hairline).frame(width: StrokeRole.hairline)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.top, PanelRole.statsTop)
        .padding(.bottom, PanelRole.statsBottom)
    }
}

/// The head over the agent rows (`.a-head`): "Agent" at the leading edge and "Sessions" at the trailing one when a split
/// exists, 12 `ink3`, 6 above the rows.
struct PanelAgentHead: View {
    var leading = "Agent"
    var trailing: String?

    var body: some View {
        HStack {
            Text(leading)
            Spacer(minLength: 0)
            if let trailing { Text(trailing) }
        }
        .typeRole(.quiet)
        .foregroundStyle(ColorRole.ink3)
        .padding(.bottom, PanelRole.agentHeadBottom)
    }
}

/// Where an agent reads an item from (`.a-src`, mock D25, D26): nothing (the agent lacks it), a plain source ("own folder",
/// "from a plugin"), another folder it reads ("reads `~/.agents/skills`"), or several copies, which is amber.
enum PanelAgentSource: Hashable, Sendable {
    case none
    case text(String)
    case path(String)
    case copies(Int)
    /// The file the item lives in, in monospace `ink2` (an Inbox Hook's or Rule's settings file, a session's project).
    case file(String)

    /// The amber line for an agent that loads the same item from several folders (D26: copies are never hidden).
    static func copiesLine(_ count: Int) -> String { "reads \(NumberWording.plural(count, "copy", "copies"))" }

    var isWarning: Bool {
        if case .copies = self { return true }
        return false
    }
}

/// An agent row's usage column (`.a-use`): hidden when there is no per-agent split, "–" when this agent's count is not on
/// record (S2, S35), else a meter at the count's share of the top count and the count.
enum PanelAgentUsage: Hashable, Sendable {
    case hidden
    case unknown
    case sessions(Int, top: Int)

    /// The meter's share, 0 to 1; nil when no meter shows.
    var share: CGFloat? {
        guard case .sessions(let count, let top) = self else { return nil }
        guard top > 0 else { return 0 }
        return min(1, max(0, CGFloat(count) / CGFloat(top)))
    }
}

/// One agent row of the panel (`ul.agents > li`): 40 pt, a hairline above, the logo tile, the name in a 104 column (`ink2`
/// when the agent lacks the item), where it reads the item from, the usage column (132: a 6 pt `meterFillHigh` meter and the
/// count, or "–"), then the agent's action (trash icon button or Add), which the screen hands in.
struct PanelAgentRow<Logo: View, Action: View>: View {
    let name: String
    var isMissing = false
    var source: PanelAgentSource = .none
    var usage: PanelAgentUsage = .hidden
    private let logo: Logo
    private let action: Action

    init(name: String, isMissing: Bool = false, source: PanelAgentSource = .none, usage: PanelAgentUsage = .hidden,
         @ViewBuilder logo: () -> Logo, @ViewBuilder action: () -> Action) {
        self.name = name
        self.isMissing = isMissing
        self.source = source
        self.usage = usage
        self.logo = logo()
        self.action = action()
    }

    var body: some View {
        HStack(spacing: PanelRole.agentRowGap) {
            logo
            Text(name)
                .typeRole(.bodyText)
                .foregroundStyle(isMissing ? ColorRole.ink2 : ColorRole.ink)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: PanelRole.agentNameColumn, alignment: .leading)
            sourceLine
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            usageColumn
            action
        }
        .frame(height: PanelRole.agentRowHeight)
        .overlay(alignment: .top) { PanelHairline() }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var sourceLine: some View {
        switch source {
        case .none:
            Color.clear.frame(height: 0)
        case .text(let text):
            Text(text).typeRole(.quiet).foregroundStyle(ColorRole.ink3)
        case .path(let path):
            (Text("reads ").typeRole(.quiet).foregroundStyle(ColorRole.ink3)
                + Text(path).typeRole(.mono).foregroundStyle(ColorRole.ink2))
        case .copies(let count):
            Text(PanelAgentSource.copiesLine(count)).typeRole(.quiet).foregroundStyle(ColorRole.stateAttention)
        case .file(let path):
            Text(verbatim: path).typeRole(.mono).foregroundStyle(ColorRole.ink2).help(path)
        }
    }

    @ViewBuilder private var usageColumn: some View {
        switch usage {
        case .hidden:
            EmptyView()
        case .unknown:
            Text("–")
                .typeRole(.bodyText)
                .foregroundStyle(ColorRole.ink3)
                .frame(width: PanelRole.agentUseColumn, alignment: .trailing)
                .accessibilityLabel("No per-agent count on record")
        case .sessions(let count, _):
            HStack(spacing: PanelRole.agentUseGap) {
                Capsule()
                    .fill(ColorRole.raisedSurface)
                    .frame(height: PanelRole.agentMeterHeight)
                    .overlay(alignment: .leading) {
                        GeometryReader { geometry in
                            Capsule()
                                .fill(ColorRole.meterFillHigh)
                                .frame(width: geometry.size.width * (usage.share ?? 0))
                        }
                    }
                    .accessibilityHidden(true)
                FigureText("\(count)", role: .bodyMedium)
                    .foregroundStyle(ColorRole.ink)
                    .frame(width: PanelRole.agentCountWidth, alignment: .trailing)
            }
            .frame(width: PanelRole.agentUseColumn)
        }
    }
}

extension PanelAgentRow where Action == EmptyView {
    init(name: String, isMissing: Bool = false, source: PanelAgentSource = .none, usage: PanelAgentUsage = .hidden,
         @ViewBuilder logo: () -> Logo) {
        self.init(name: name, isMissing: isMissing, source: source, usage: usage, logo: logo) { EmptyView() }
    }
}

/// The head of a panel list or a card (`.card-head`): the title at 13/500 and, at the trailing edge, its count at 12 `ink3`
/// ("Never used", "4 skills"), 8 above the rows.
struct PanelListHead: View {
    let title: String
    var count: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: PanelRole.listHeadGap) {
            Text(title)
                .typeRole(.bodyMedium)
                .foregroundStyle(ColorRole.ink)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let count {
                FigureText(count, role: .quiet)
                    .foregroundStyle(ColorRole.ink3)
                    .lineLimit(1)
            }
        }
        .padding(.bottom, PanelRole.listHeadBottom)
    }
}

/// The rows of a panel task list (`ul.acts`): each top-level view is one row, 8 above and below with a hairline between two
/// rows; the first has no space above and the last none below (`.rail.one .acts li:first-child`, `:last-child`).
struct PanelTaskList<Rows: View>: View {
    private let rows: Rows

    init(@ViewBuilder rows: () -> Rows) { self.rows = rows() }

    var body: some View {
        Group(subviews: rows) { subviews in
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(subviews.enumerated()), id: \.offset) { index, subview in
                    subview
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, index == 0 ? 0 : PanelRole.taskRowPadding)
                        .padding(.bottom, subview.id == subviews.last?.id ? 0 : PanelRole.taskRowPadding)
                        .overlay(alignment: .top) {
                            if index > 0 { PanelHairline() }
                        }
                }
            }
        }
    }
}

/// One task row (`rowAct()`): the name at 13 (monospace 12 for a command, `.acts code`; cut with an ellipsis; the full
/// name is its help; `isMono` for a command or a Rules pattern), with an optional 13 pt `ink3` marker after it (a project Hook's lock), under it a 12 `ink3` line the
/// screen fills (the strip and a short value), and the row's buttons at the trailing edge, 6 apart.
struct PanelTaskRow<SubLine: View, Trailing: View>: View {
    let name: String
    var isMono = false
    var marker: FrameIcon?
    var markerHelp = ""
    private let subLine: SubLine
    private let trailing: Trailing

    init(name: String, isMono: Bool = false, marker: FrameIcon? = nil, markerHelp: String = "", @ViewBuilder subLine: () -> SubLine,
         @ViewBuilder trailing: () -> Trailing) {
        self.name = name
        self.isMono = isMono
        self.marker = marker
        self.markerHelp = markerHelp
        self.subLine = subLine()
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: PanelRole.taskRowGap) {
            VStack(alignment: .leading, spacing: PanelRole.taskTextGap) {
                HStack(spacing: SpaceRole.step6) {
                    Text(verbatim: name)
                        .typeRole(isMono ? .mono : .bodyText)
                        .foregroundStyle(ColorRole.ink)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(name)
                    if let marker {
                        FrameGlyph(marker, side: FigureListRole.markerIcon, ink: ColorRole.ink3, label: markerHelp.isEmpty ? nil : markerHelp)
                            .help(markerHelp)
                            .fixedSize()
                    }
                }
                subLine
                    .typeRole(.quiet)
                    .foregroundStyle(ColorRole.ink3)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: PanelRole.taskTrailingGap) { trailing }
                .fixedSize()
        }
        .accessibilityElement(children: .contain)
    }
}

/// The "See all" row under a task list (`.links.tail.seeall`, mock D14 O3): a hairline 2 under the last row, then 12 to a
/// violet line of text and a chevron at the trailing edge. The whole row takes the click.
struct PanelSeeAllRow: View {
    let text: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PanelRole.noteGap) {
                Text(text)
                    .typeRole(.bodyText)
                    .foregroundStyle(ColorRole.suggestInk)
                    .lineLimit(1)
                Spacer(minLength: 0)
                FrameGlyph(.chevronRight, side: SizeRole.icon14, ink: ColorRole.ink3)
            }
            .padding(.top, PanelRole.seeAllTop)
            .overlay(alignment: .top) { PanelHairline() }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .padding(.top, PanelRole.seeAllOffset)
    }
}

/// The amber note (`.note`; the removal review): `stateAttention` text on `noteFill`, radius 10, 13 pt, the info glyph, 12
/// above and below and 16 beside.
struct PanelNote: View {
    let text: String
    var icon: FrameIcon = .info

    var body: some View {
        HStack(alignment: .top, spacing: PanelRole.noteGap) {
            FrameGlyph(icon, side: SizeRole.icon16, ink: ColorRole.stateAttention)
                .padding(.top, PanelRole.noteIconDrop)
                .accessibilityHidden(true)
            Text(text)
                .typeRole(.bodyText)
                .foregroundStyle(ColorRole.stateAttention)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, PanelRole.notePaddingVertical)
        .padding(.horizontal, PanelRole.notePaddingHorizontal)
        .background(RoundedRectangle(cornerRadius: RadiusRole.step10).fill(ColorRole.noteFill))
    }
}

/// The panel as a sheet from the right (mock S96, below `FrameRole.sheetBelowWidth`): the `sheetScrimFill` scrim over the
/// split (radius 14, like the cards under it) and the panel, `min(460, 100%)` wide, at the trailing edge, full height. Hand
/// it a `RightPanel(scrolls: true, isSheet: true)`. It exists only while an item is selected or in the removal review; the
/// screen decides that and closes it with the panel's `×` (Cancel in the review), Esc, or a click on the scrim
/// (`onScrimTap`), as every overlay closes on an outside click.
struct PanelSheet<Panel: View>: View {
    private let panel: Panel
    private let onScrimTap: (() -> Void)?

    init(onScrimTap: (() -> Void)? = nil, @ViewBuilder panel: () -> Panel) {
        self.onScrimTap = onScrimTap
        self.panel = panel()
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .trailing) {
                RoundedRectangle(cornerRadius: RadiusRole.step14)
                    .fill(ColorRole.sheetScrimFill)
                    .contentShape(RoundedRectangle(cornerRadius: RadiusRole.step14))
                    .onTapGesture { onScrimTap?() }
                    .accessibilityHidden(true)
                panel
                    .frame(width: PanelRole.sheetWidth(available: geometry.size.width))
                    .frame(maxHeight: .infinity)
            }
        }
    }
}

extension View {
    /// A card's ground, edge and corner: `fill`, a 1 pt `edge` inside the box, `radius` (CSS `border-radius`, not continuous).
    func edgedCard(fill: Color, edge: Color, radius: CGFloat) -> some View {
        background(RoundedRectangle(cornerRadius: radius).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(edge, lineWidth: StrokeRole.hairline))
            .clipShape(RoundedRectangle(cornerRadius: radius))
    }
}

private struct PanelSheetKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The panel a page draws itself (`FramePageContent.ownsPanel`) is shown as the sheet below 1100 wide (mock S96): it
    /// takes the sheet's edge and shadow (`RightPanel(isSheet:)`).
    var isPanelSheet: Bool {
        get { self[PanelSheetKey.self] }
        set { self[PanelSheetKey.self] = newValue }
    }
}

/// An agent row's icon action (`.row-act`): the 16 pt glyph in `ink3` on a 24 pt hit area, no ground or edge at rest, the
/// row hover fill under it on hover; `title` is its accessible name and tooltip. A write running on it draws the spinner.
struct PanelRowIconButton: View {
    let icon: FrameIcon
    let title: String
    var isPending = false
    let action: () -> Void

    @State private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: RadiusRole.step6).fill(isHovered && isEnabled ? ColorRole.hoverFill : .clear)
                if isPending {
                    ButtonSpinner().foregroundStyle(ColorRole.ink3)
                } else {
                    FrameGlyph(icon, side: SizeRole.icon16, ink: ColorRole.ink3)
                }
            }
            .frame(width: SizeRole.badgeHeight, height: SizeRole.badgeHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .disabled(isPending)
        .opacity(isEnabled ? 1 : OpacityRole.disabled)
        .onHover { isHovered = $0 }
        .help(title)
        .accessibilityLabel(title)
    }
}
