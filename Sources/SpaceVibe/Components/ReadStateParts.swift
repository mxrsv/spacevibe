import SwiftUI

// The dark mock's pending and failure parts (system.md section 3 "Pending parts" and "States sheet"; `base.css` `.sk`,
// `.card-foot.rd`, `.pending-read`; `pages/states.mjs` mock S73 to S75; PT-R2). A page draws its scanning, failed and stale
// states from these, never a new look (mock D44).

/// A pending value while a read runs (`.sk`, mock S73): a `raisedSurface` block at the size of what it stands in for, never
/// a 0 that looks final. The size comes from the caller (a name line, a rank tile, a hero figure). It does not shimmer:
/// the design system has no looping motion (`MotionRole`).
struct SkeletonBlock: View {
    var width: CGFloat?
    let height: CGFloat
    var corner: CornerRole = .radius(RadiusRole.step6)

    var body: some View {
        CornerRoleShape(corner)
            .fill(ColorRole.raisedSurface)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil)
            .accessibilityHidden(true)
    }
}

/// What the reading foot says after "Reading": the path in monospace, then the step (`· agent 2 of 5`).
enum ReadingFootText {
    /// "agent 2 of 5": which pinned agent's folders the read is on.
    static func agentStep(_ index: Int, of total: Int) -> String { "agent \(index) of \(total)" }

    /// The line read aloud: "Reading ~/.codex/skills, agent 2 of 5".
    static func spoken(path: String?, step: String?, verb: String = "Reading") -> String {
        [verb + (path.map { " \($0)" } ?? ""), step].compactMap { $0 }.joined(separator: ", ")
    }
}

/// The muted line at the foot of a list card (`.card-foot`, mock S41): a hairline, then 12 below it one line at 12 `ink3`,
/// e.g. "Amp: subagents not supported yet".
struct ListFootNote: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .typeRole(.quiet)
            .foregroundStyle(ColorRole.ink3)
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.top, PendingRole.footTop)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) { PanelHairline() }
    }
}

/// The reading foot of a list card while a read runs (`p.card-foot.rd`, mock S73): a hairline, then 12 below it a 120 × 3
/// track with a still fill and "Reading `~/.codex/skills` · agent 2 of 5" at 12 `ink3` (the path in monospace `ink2`).
struct ReadingFoot: View {
    var path: String?
    var step: String?
    /// The word before the path: "Reading", or "Measuring" while Clean measures sizes (`clean-measuring`).
    var verb = "Reading"

    var body: some View {
        HStack(spacing: PendingRole.readingGap) {
            Capsule()
                .fill(ColorRole.raisedSurface)
                .frame(width: PendingRole.readingTrackWidth, height: PendingRole.readingTrackHeight)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(ColorRole.ink3)
                        .frame(width: PendingRole.readingTrackWidth * PendingRole.readingTrackFillShare)
                }
                .accessibilityHidden(true)
            line
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.top, PendingRole.footTop)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { PanelHairline() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ReadingFootText.spoken(path: path, step: step, verb: verb))
    }

    private var line: Text {
        var text = Text(verb).typeRole(.quiet).foregroundStyle(ColorRole.ink3)
        if let path {
            text = text + Text(" ").typeRole(.quiet) + Text(path).typeRole(.mono).foregroundStyle(ColorRole.ink2)
        }
        if let step {
            text = text + Text(" · \(step)").typeRole(.quiet).foregroundStyle(ColorRole.ink3)
        }
        return text
    }
}

/// The 5 pt pending dot that stands in for a sidebar count while a read runs (`.pending-read`, mock S73): `ink3` at 70 %.
/// Activity keeps its live dot instead; the sidebar decides that.
struct PendingDot: View {
    var body: some View {
        Circle()
            .fill(ColorRole.ink3)
            .opacity(PendingRole.pendingDotOpacity)
            .frame(width: PendingRole.pendingDot, height: PendingRole.pendingDot)
            .accessibilityLabel("Reading")
    }
}

/// The page when its read failed (`.sf-card`, mock S74): one card and nothing else (no tiles, filters or panel). A 36 pt
/// tile in the red badge fill with the alert glyph, the 25 pt headline, one sentence (the path in monospace, then why), and
/// the one filled Try Again button the screen hands in.
struct ReadFailedCard<Action: View>: View {
    let title: String
    var path: String?
    let reason: String
    private let action: Action

    init(title: String, path: String? = nil, reason: String, @ViewBuilder action: () -> Action) {
        self.title = title
        self.path = path
        self.reason = reason
        self.action = action()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            FrameGlyph(.warning, side: PendingRole.failedGlyphSide, ink: ColorRole.stateCritical)
                .frame(width: PendingRole.failedTileSide, height: PendingRole.failedTileSide)
                .background(RoundedRectangle(cornerRadius: RadiusRole.step10).fill(ColorRole.criticalBadgeFill))
                .accessibilityHidden(true)
            Text(title)
                .typeRole(.pageTitle)
                .foregroundStyle(ColorRole.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, PendingRole.failedTitleTop)
                .accessibilityAddTraits(.isHeader)
            sentence
                .typeRole(.pageText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: PendingRole.failedTextMaxWidth, alignment: .leading)
                .padding(.top, PendingRole.failedTextTop)
            action
                .padding(.top, PendingRole.failedActionTop)
        }
        .padding([.top, .horizontal], PendingRole.failedPadding)
        .padding(.bottom, PendingRole.failedBottomPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .edgedCard(fill: ColorRole.groupSurface, edge: ColorRole.hairline, radius: RadiusRole.step14)
        .accessibilityElement(children: .contain)
    }

    private var sentence: Text {
        let rest = Text(reason).typeRole(.pageText).foregroundStyle(ColorRole.ink2)
        guard let path else { return rest }
        return Text(path).typeRole(.smallMono).foregroundStyle(ColorRole.ink) + Text(" ").typeRole(.pageText) + rest
    }
}

/// The stale banner at the top of a list card (`.stale`, mock S75): `raisedSurface`, radius 10, the clock glyph, one
/// sentence at 13 `ink2` ("Showing the reading from 12 min ago. The last refresh failed."), and the secondary Try Again
/// button the screen hands in; 12 above the list head.
struct StaleBanner<Action: View>: View {
    let text: String
    private let action: Action

    init(_ text: String, @ViewBuilder action: () -> Action) {
        self.text = text
        self.action = action()
    }

    var body: some View {
        HStack(spacing: PendingRole.staleGap) {
            FrameGlyph(.clock, side: SizeRole.icon16, ink: ColorRole.ink3)
                .accessibilityHidden(true)
            Text(text)
                .typeRole(.bodyText)
                .foregroundStyle(ColorRole.ink2)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            action
        }
        .padding(.vertical, PendingRole.staleInset)
        .padding(.leading, PendingRole.staleLeading)
        .padding(.trailing, PendingRole.staleInset)
        .background(RoundedRectangle(cornerRadius: RadiusRole.step10).fill(ColorRole.raisedSurface))
        .padding(.bottom, PendingRole.staleBottom)
        .accessibilityElement(children: .contain)
    }
}

/// A ranked list row while the scan counts (`states.mjs` `skRow`, mock S73): skeleton blocks where the rank tile, the name,
/// each agent tile and the count go, no meter. `index` picks the name width so the column does not look ruled. Put it inside
/// a `ListRowSurface`.
struct RankedSkeletonColumns: View {
    let index: Int
    let agents: Int

    var body: some View {
        let widths = PendingRole.skeletonNameWidths
        HStack(spacing: SpaceRole.step12) {
            SkeletonBlock(width: PendingRole.skeletonRankWidth, height: PendingRole.skeletonRankHeight)
                .frame(width: FigureListRole.rankColumn, alignment: .leading)
            SkeletonBlock(width: widths[index % widths.count], height: PendingRole.skeletonLineHeight,
                          corner: .radius(PendingRole.skeletonLineCorner))
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: SpaceRole.step4) {
                ForEach(0..<agents, id: \.self) { _ in SkeletonBlock(width: SizeRole.agentTileSide, height: SizeRole.agentTileSide) }
            }
            Color.clear.frame(width: FigureListRole.meterColumn, height: 0)
            SkeletonBlock(width: PendingRole.skeletonNumberWidth, height: PendingRole.skeletonLineHeight,
                          corner: .radius(PendingRole.skeletonLineCorner))
                .frame(width: FigureListRole.numberColumn, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Counting")
    }
}

/// A panel task row while the scan counts (`pendingTask`): a name block over a sub-line block. Put it in a `PanelTaskList`.
struct PanelSkeletonTaskRow: View {
    let index: Int

    var body: some View {
        let widths = PendingRole.skeletonTaskNameWidths
        VStack(alignment: .leading, spacing: PanelRole.taskTextGap) {
            SkeletonBlock(width: widths[index % widths.count], height: PendingRole.skeletonTaskNameHeight,
                          corner: .radius(PendingRole.skeletonLineCorner))
            SkeletonBlock(width: PendingRole.skeletonTaskSubWidth, height: PendingRole.skeletonTaskSubHeight,
                          corner: .radius(PendingRole.skeletonLineCorner))
        }
        .accessibilityHidden(true)
    }
}
