import SwiftUI

// The Limits parts of the dark mock that the shared set lacked (`src/pages/limits.mjs`, mock L1 to L8; PT-R2): the meter's
// key, the two-line Window row and its pending form, the Unmeasurable line, a note row under a group head, and the panel's
// pace head, verdict, fact list and pending sections. Each reads tokens only; the page hands in the words.

extension PaceTone {
    /// The ink of a row's state glyph and word, and of the panel's tone (mock L1: amber behind, red over or at 5% or less,
    /// `ink3` when not judged or on pace).
    var ink: Color {
        switch self {
        case .onPace, .stale: ColorRole.ink3
        case .behind: ColorRole.stateAttention
        case .over: ColorRole.stateCritical
        }
    }
}

/// The meter's key in a card head (`.mt-key`): a fill swatch and "Left", then a tick swatch and "Time left", 12 `ink3`. In a
/// panel the swatch is `meterFillHigh`, as panel meters are (mock S69).
struct PaceMeterKey: View {
    var inPanel = false

    var body: some View {
        HStack(spacing: FigureListRole.paceKeyGap) {
            Capsule().fill(inPanel ? ColorRole.meterFillHigh : ColorRole.meterFill)
                .frame(width: FigureListRole.paceKeyFillWidth, height: FigureListRole.paceMeter)
            Text("Left")
            Capsule().fill(ColorRole.ink2)
                .frame(width: FigureListRole.paceTickWidth, height: FigureListRole.paceKeyTickHeight)
                .padding(.leading, FigureListRole.paceKeyTickLead)
            Text("Time left")
        }
        .typeRole(.quiet)
        .foregroundStyle(ColorRole.ink3)
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The fill is what is left; the tick is the share of time left")
    }
}

/// What a Window row shows at its reset slot (mock L5).
enum PaceRowReset: Equatable, Sendable {
    /// "in 6d 4h".
    case span(String)
    /// The last stretch before a reset: the clock in tabular figures ("47:30"), then the reset's clock time.
    case countdown(clock: String, at: String, spoken: String)
    /// A line with no time: "Reset passed".
    case plain(String)
}

/// A Window row's columns (`.lm .all li.w`, mock L2): line 1 the state glyph, the name and the state word, the share left at
/// the right; line 2 the meter with its pace tick and the reset. Glyph 16, trailing column 116, 12 between columns and 8
/// between lines. Put it in a `ListRowSurface(height: .twoLine)`; the selected row brightens the meter and the reset.
struct PaceWindowRowColumns: View {
    let glyph: FrameIcon?
    var glyphHelp = ""
    let name: String
    let word: String?
    let share: String
    /// The share is drawn quiet: a reading too old to judge, or a Window past its reset.
    var isShareQuiet = false
    let leftShare: Double
    let timeLeftShare: Double?
    let tone: PaceTone
    let reset: PaceRowReset

    @Environment(\.listRowLight) private var light

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: SpaceRole.step12, verticalSpacing: FigureListRole.windowLineGap) {
            GridRow {
                glyphView
                HStack(alignment: .firstTextBaseline, spacing: SpaceRole.step8) {
                    Text(name).typeRole(.bodyText).foregroundStyle(ColorRole.ink).lineLimit(1).truncationMode(.tail)
                    if let word {
                        Text(word).typeRole(.quiet).foregroundStyle(tone.ink).lineLimit(1).fixedSize()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                FigureText(share, role: isShareQuiet ? .bodyText : .bodyMedium)
                    .foregroundStyle(isShareQuiet ? ColorRole.ink3 : ColorRole.ink)
                    .lineLimit(1)
                    .frame(width: FigureListRole.windowTrailingColumn, alignment: .trailing)
            }
            GridRow {
                Color.clear.frame(width: FigureListRole.windowGlyphColumn, height: 0)
                PaceMeter(leftShare: leftShare, timeLeftShare: timeLeftShare, tone: tone)
                resetView
                    .frame(width: FigureListRole.windowTrailingColumn, alignment: .trailing)
            }
        }
    }

    @ViewBuilder private var glyphView: some View {
        if let glyph {
            FrameGlyph(glyph, side: SizeRole.icon14, ink: tone.ink, label: glyphHelp)
                .frame(width: FigureListRole.windowGlyphColumn, alignment: .leading)
                .help(glyphHelp)
        } else {
            Color.clear.frame(width: FigureListRole.windowGlyphColumn, height: 0)
        }
    }

    @ViewBuilder private var resetView: some View {
        let ink = light.isSelected ? ColorRole.ink2 : ColorRole.ink3
        switch reset {
        case .span(let text), .plain(let text):
            Text(text).typeRole(.quiet).foregroundStyle(ink).lineLimit(1)
        case .countdown(let clock, let at, let spoken):
            HStack(alignment: .firstTextBaseline, spacing: FigureListRole.windowCountdownGap) {
                FigureText(clock, role: .quietMedium).foregroundStyle(ColorRole.ink2)
                Text(at).typeRole(.quiet).foregroundStyle(ink)
            }
            .lineLimit(1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
        }
    }
}

/// A Window row while Limits measures (`skRow`): blocks where the name, the share and the reset go, an empty meter track.
/// `index` picks the name width. Put it in a `ListRowSurface(height: .twoLine)`.
struct PaceSkeletonRowColumns: View {
    let index: Int

    var body: some View {
        let widths = PendingRole.skeletonWindowNameWidths
        Grid(alignment: .leading, horizontalSpacing: SpaceRole.step12, verticalSpacing: FigureListRole.windowLineGap) {
            GridRow {
                Color.clear.frame(width: FigureListRole.windowGlyphColumn, height: 0)
                SkeletonBlock(width: widths[index % widths.count], height: PendingRole.skeletonLineHeight,
                              corner: .radius(PendingRole.skeletonLineCorner))
                    .frame(maxWidth: .infinity, alignment: .leading)
                SkeletonBlock(width: PendingRole.skeletonShareWidth, height: PendingRole.skeletonLineHeight,
                              corner: .radius(PendingRole.skeletonLineCorner))
                    .frame(width: FigureListRole.windowTrailingColumn, alignment: .trailing)
            }
            GridRow {
                Color.clear.frame(width: FigureListRole.windowGlyphColumn, height: 0)
                Capsule().fill(ColorRole.raisedSurface).frame(height: FigureListRole.paceMeter)
                SkeletonBlock(width: PendingRole.skeletonResetWidth, height: PendingRole.skeletonSmallHeight,
                              corner: .radius(PendingRole.skeletonLineCorner))
                    .frame(width: FigureListRole.windowTrailingColumn, alignment: .trailing)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reading")
    }
}

/// A group head's note while its source is read: a 120 × 10 block.
struct GroupHeadNoteSkeleton: View {
    var body: some View {
        SkeletonBlock(width: PendingRole.skeletonHeadNoteWidth, height: PendingRole.skeletonSmallHeight,
                      corner: .radius(PendingRole.skeletonLineCorner))
    }
}

/// The one line for the agents a list cannot measure (`li.grp.un`, RD-R10, mock L3): 56 high, a hairline above, 8 above
/// that, the agents' strip, then the title at 13/500 `ink2` over a 12 `ink3` sentence.
struct UnmeasurableAgentsLine: View {
    let entries: [AgentLogoStrip.Entry]
    let title: String
    let text: String

    var body: some View {
        HStack(spacing: SpaceRole.step12) {
            AgentLogoStrip(entries: entries)
            VStack(alignment: .leading, spacing: FigureListRole.unmeasurableTextGap) {
                Text(title).typeRole(.bodyMedium).foregroundStyle(ColorRole.ink2).lineLimit(1)
                Text(text).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1).truncationMode(.tail)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SpaceRole.step8)
        .frame(height: SizeRole.limitsRowHeight)
        .overlay(alignment: .top) { PanelHairline() }
        .padding(.top, FigureListRole.unmeasurableTop)
        .help(text)
        .accessibilityElement(children: .combine)
    }
}

/// One line under a group head instead of its rows (an agent whose record is missing or unreadable): the sentence at 13
/// `ink3` (up to three lines), its one small button under it, at least 56 high like a row.
struct ListGroupNote<Action: View>: View {
    let text: String
    private let action: Action

    init(_ text: String, @ViewBuilder action: () -> Action) {
        self.text = text
        self.action = action()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SpaceRole.step8) {
            Text(text)
                .typeRole(.bodyText)
                .foregroundStyle(ColorRole.ink3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: FigureListRole.groupNoteMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            action
        }
        .padding(.horizontal, SpaceRole.step8)
        .padding(.vertical, SpaceRole.step8)
        .frame(minHeight: SizeRole.limitsRowHeight)
    }
}

/// The head of the panel's pace section (`.card-head` with `.mt-key`): the title at 13/500, the meter's key at the right.
struct PaceSectionHead: View {
    let title: String
    var showsKey = true

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: PanelRole.listHeadGap) {
            Text(title).typeRole(.bodyMedium).foregroundStyle(ColorRole.ink).lineLimit(1).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if showsKey { PaceMeterKey(inPanel: true) }
        }
        .padding(.bottom, PanelRole.listHeadBottom)
    }
}

/// The panel's big meter (`.mt.big`, mock L1) with its 8 above and 12 under.
struct PaceBigMeter: View {
    let leftShare: Double?
    let timeLeftShare: Double?
    let tone: PaceTone

    var body: some View {
        PaceMeter(leftShare: leftShare ?? 0, timeLeftShare: timeLeftShare, tone: tone, big: true)
            .padding(.top, FigureListRole.paceBigTop)
            .padding(.bottom, FigureListRole.paceBigBottom)
    }
}

/// The verdict under the big meter (`.lm-verdict`, mock L7): the state badge, then its sentence at 13 `ink2`.
struct PaceVerdict: View {
    let badge: String
    let tone: ToneBadge.Tone
    var icon: FrameIcon?
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: PanelRole.verdictGap) {
            ToneBadge(badge, tone: tone, icon: icon)
            Text(text)
                .typeRole(.panelProse)
                .foregroundStyle(ColorRole.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// One fact of the panel's fact list: its label and value ("Window length", "7 days"). `wraps`: a long value (a reason, a
/// project list) wraps in a taller row instead of an ellipsis (`.ac-kv li.tall`).
struct PanelFact: Hashable, Sendable {
    let label: String
    let value: String
    var wraps = false
}

/// The panel's fact list (`.lm-kv`): 40 pt rows with a hairline between, the label at 12 `ink3` in a 112 column, the value
/// at 13 `ink`.
struct PanelFactList: View {
    let facts: [PanelFact]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(facts.enumerated()), id: \.offset) { index, fact in
                PanelFactRow(fact.label, isFirst: index == 0, wraps: fact.wraps) {
                    if fact.wraps {
                        Text(fact.value).typeRole(.bodyText).foregroundStyle(ColorRole.ink).fixedSize(horizontal: false, vertical: true)
                    } else {
                        FigureText(fact.value, role: .bodyText).foregroundStyle(ColorRole.ink).lineLimit(1).truncationMode(.tail)
                    }
                }
            }
        }
    }
}

/// One row of a fact list whose value is a view (a badge, a figure with a quiet note; Activity's `.ac-kv`): the hairline
/// above unless it is the first, the label in the 112 column, the value after it. `wraps`: at least 40 high, 8 above and
/// below, the label on the value's first line.
struct PanelFactRow<Value: View>: View {
    let label: String
    var isFirst = false
    var wraps = false
    private let value: Value

    init(_ label: String, isFirst: Bool = false, wraps: Bool = false, @ViewBuilder value: () -> Value) {
        self.label = label
        self.isFirst = isFirst
        self.wraps = wraps
        self.value = value()
    }

    var body: some View {
        HStack(alignment: wraps ? .firstTextBaseline : .center, spacing: PanelRole.factGap) {
            Text(label).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1)
                .frame(width: PanelRole.factLabelColumn, alignment: .leading)
            value
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, wraps ? SpaceRole.step8 : 0)
        .frame(minHeight: PanelRole.factRowHeight)
        .frame(height: wraps ? nil : PanelRole.factRowHeight)
        .overlay(alignment: .top) { if !isFirst { PanelHairline() } }
        .accessibilityElement(children: .combine)
    }
}

/// The panel's title section while a read runs (`.sk-title`, `.sk-sub`): a tile block and a title block, a sub-line block.
struct PanelPendingTitle: View {
    var body: some View {
        VStack(alignment: .leading, spacing: PanelRole.subLineGap) {
            HStack(spacing: PanelRole.titleGap) {
                SkeletonBlock(width: PendingRole.skeletonTileSide, height: PendingRole.skeletonTileSide, corner: .radius(RadiusRole.step8))
                SkeletonBlock(width: PendingRole.skeletonTitleWidth, height: PendingRole.skeletonTitleHeight,
                              corner: .radius(PendingRole.skeletonLineCorner))
            }
            SkeletonBlock(width: PendingRole.skeletonSubWidth, height: PendingRole.skeletonLineHeight,
                          corner: .radius(PendingRole.skeletonLineCorner))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reading")
    }
}

/// The stats row while a read runs: each label over a figure block, divided like `PanelStatsRow`.
struct PanelPendingStatsRow: View {
    let labels: [String]

    var body: some View {
        let widths = PendingRole.skeletonFigureWidths
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                VStack(alignment: .leading, spacing: PanelRole.statLabelGap) {
                    Text(label).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1)
                    SkeletonBlock(width: widths[index % widths.count], height: PendingRole.skeletonFigureHeight,
                                  corner: .radius(PendingRole.skeletonLineCorner))
                }
                .padding(.leading, index == 0 ? 0 : PanelRole.statDividerPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .leading) {
                    if index > 0 { Rectangle().fill(ColorRole.hairline).frame(width: StrokeRole.hairline) }
                }
            }
        }
        .padding(.top, PanelRole.statsTop)
        .padding(.bottom, PanelRole.statsBottom)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reading")
    }
}

/// A sentence block under a pending meter (`.sk-sub`).
struct PanelPendingLine: View {
    var body: some View {
        SkeletonBlock(width: PendingRole.skeletonProseWidth, height: PendingRole.skeletonLineHeight,
                      corner: .radius(PendingRole.skeletonLineCorner))
            .padding(.top, PendingRole.skeletonProseTop)
    }
}
