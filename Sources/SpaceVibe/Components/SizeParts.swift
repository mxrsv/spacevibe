import SwiftUI

// Clean's list and panel parts of the dark mock (`src/pages/clean.mjs`, mock C1 to C12, D47 "num"): the sized row's columns
// and the panel's log bucket row. Tokens only; the screen hands in the words and the shares.

/// What a sized row's meter column shows (mock C2, C6): a neutral meter at the row's share of the largest size (the three
/// largest in the brighter grey), "In use" for a locked row, or nothing (under 1 MB, no files, read-only, unknown).
enum SizedRowMiddle: Hashable, Sendable {
    case none
    case meter(share: Double, isHigh: Bool)
    case word(String)
}

/// What a sized row's size column shows (mock C2): a size ("1.4 MB", 500 weight), a quiet word ("No files", "Unknown", "–"),
/// or a skeleton while the sizes are measured (mock D44: never a 0 that looks final).
enum SizedRowSize: Hashable, Sendable {
    case figure(String)
    case quiet(String)
    case pending
}

/// One sized row's columns (`.cl-page .all li`): the kind tile, the name (monospace 12 for a path or a command) with its
/// 13 pt marker (lock, clock), the agent strip, the 64 meter column and the 80 size column, right-aligned. A dimmed row (in
/// use, read-only, unknown) draws its name in `ink2`, its meter in the plain grey and its size at 400 in `ink3`. Put it
/// inside a `ListRowSurface`.
struct SizedRowColumns: View {
    let icon: FrameIcon
    let kindWord: String
    let name: String
    var isMono = false
    var marker: FrameIcon?
    var markerHelp = ""
    let strip: [AgentLogoStrip.Entry]
    var middle: SizedRowMiddle = .none
    let size: SizedRowSize
    var isDimmed = false

    @Environment(\.listRowLight) private var light

    var body: some View {
        HStack(spacing: SpaceRole.step12) {
            KindTile(icon: icon, word: kindWord)
            HStack(spacing: SpaceRole.step6) {
                Text(verbatim: name)
                    .typeRole(isMono ? .mono : light.isSelected && !isDimmed ? .bodyMedium : .bodyText)
                    .foregroundStyle(isDimmed ? ColorRole.ink2 : ColorRole.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: marker == nil ? .infinity : nil, alignment: .leading)
                if let marker {
                    FrameGlyph(marker, side: FigureListRole.markerIcon, ink: ColorRole.ink3, label: markerHelp.isEmpty ? nil : markerHelp)
                        .help(markerHelp)
                        .fixedSize()
                    Spacer(minLength: 0)
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            // The name gives way first: the strip and the two columns keep their widths, a long name ends in an ellipsis.
            AgentLogoStrip(entries: strip).layoutPriority(1)
            middleColumn.frame(width: FigureListRole.sizeMeterColumn, alignment: .trailing).layoutPriority(1)
            sizeColumn.frame(width: FigureListRole.sizeColumn, alignment: .trailing).layoutPriority(1)
        }
    }

    @ViewBuilder private var middleColumn: some View {
        switch middle {
        case .none:
            Color.clear.frame(height: 0)
        case .meter(let share, let isHigh):
            UsageMeter(share: share, isHigh: isHigh && !isDimmed)
        case .word(let word):
            Text(word).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1).fixedSize()
        }
    }

    @ViewBuilder private var sizeColumn: some View {
        switch size {
        case .figure(let text):
            FigureText(text, role: isDimmed ? .bodyText : .bodyMedium)
                .foregroundStyle(isDimmed ? ColorRole.ink3 : ColorRole.ink)
                .lineLimit(1)
        case .quiet(let text):
            Text(text).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1)
        case .pending:
            SkeletonBlock(width: FigureListRole.sizePendingWidth, height: PendingRole.skeletonLineHeight,
                          corner: .radius(PendingRole.skeletonLineCorner))
        }
    }
}

/// One log bucket of the panel (`.agents.cl-bk li`): 40 high with a hairline above, the age ("30 days", 500 and `ink` for the
/// age the list shows, else `ink2`), the file count right-aligned in `ink3`, a 90 meter at the bucket's share of the largest,
/// and the size at 500. The buckets nest (a bucket holds every older age), so the meters never add up.
struct PanelBucketRow: View {
    let age: String
    let files: String
    let share: Double
    let size: String
    var isCurrent = false

    var body: some View {
        HStack(spacing: PanelRole.agentRowGap) {
            Text(age)
                .typeRole(isCurrent ? .bodyMedium : .bodyText)
                .foregroundStyle(isCurrent ? ColorRole.ink : ColorRole.ink2)
                .lineLimit(1)
                .frame(width: FigureListRole.bucketAgeColumn, alignment: .leading)
            FigureText(files, role: .quiet)
                .foregroundStyle(ColorRole.ink3)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Capsule()
                .fill(ColorRole.raisedSurface)
                .frame(width: FigureListRole.bucketMeterWidth, height: PanelRole.agentMeterHeight)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(ColorRole.meterFillHigh)
                        .frame(width: FigureListRole.bucketMeterWidth * UsageShare.clamped(share))
                }
                .accessibilityHidden(true)
            FigureText(size, role: .bodyMedium)
                .foregroundStyle(ColorRole.ink)
                .lineLimit(1)
                .frame(width: FigureListRole.bucketSizeColumn, alignment: .trailing)
        }
        .frame(height: PanelRole.agentRowHeight)
        .overlay(alignment: .top) { PanelHairline() }
        .accessibilityElement(children: .combine)
    }
}
