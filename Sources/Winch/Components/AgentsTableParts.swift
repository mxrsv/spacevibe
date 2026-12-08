import SwiftUI

// The Agents page's table parts (`system.md` section 3 "Table row"; the mock's `src/pages/agents-config.mjs`): the card the
// table sits in, the found mark and the pinned order's number tile. The rows themselves are `DataTableRow`, the switch
// `TrackSwitch`, the pin `ToneBadge` or `CommandButton`.

/// The card the Agents table sits in (`.table`): group surface, 1 pt `hairline`, radius 14, padding 4 6 6.
struct DataTableCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(.top, BlockRole.tableCardTop)
            .padding(.horizontal, BlockRole.tableCardSide)
            .padding(.bottom, BlockRole.tableCardSide)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .edgedCard(fill: ColorRole.groupSurface, edge: ColorRole.hairline, radius: RadiusRole.step14)
    }
}

/// Whether an agent's folders are on this Mac (`.found`): a 7 pt dot 8 before the word, "Found" with the green dot in `ink`,
/// "Not found" with the `absentDot` in `ink3`. Unknown (the readers map is not read yet, or could not be read) draws the
/// pending block while reading and "Not known" without a dot otherwise, never a guess.
struct FoundMark: View {
    enum State: Hashable, Sendable { case found, notFound, reading, unknown }

    let state: State

    var body: some View {
        switch state {
        case .found, .notFound:
            HStack(spacing: SpaceRole.step8) {
                Circle()
                    .fill(state == .found ? ColorRole.stateOk : ColorRole.absentDot)
                    .frame(width: BlockRole.foundDot, height: BlockRole.foundDot)
                    .accessibilityHidden(true)
                Text(state == .found ? "Found" : "Not found")
                    .typeRole(.bodyText)
                    .foregroundStyle(state == .found ? ColorRole.ink : ColorRole.ink3)
            }
        case .reading:
            SkeletonBlock(width: FigureListRole.statPendingWidth, height: PendingRole.skeletonTaskNameHeight,
                          corner: .radius(PendingRole.skeletonLineCorner))
                .accessibilityLabel("Reading")
        case .unknown:
            Text("Not known").typeRole(.bodyText).foregroundStyle(ColorRole.ink3)
        }
    }
}

/// A place in an ordered list (`.pins .num`): a 24 pt `raisedSurface` tile, radius 6, the number at 12/500 in `ink2`. Never
/// a medal: the order is not a rank (`RankTile`).
struct OrderNumberTile: View {
    let number: Int

    var body: some View {
        ZStack {
            CornerRoleShape(.radius(RadiusRole.step6)).fill(ColorRole.raisedSurface)
            FigureText(String(number), role: .quietMedium).foregroundStyle(ColorRole.ink2)
        }
        .frame(width: SizeRole.badgeHeight, height: SizeRole.badgeHeight)
        .accessibilityLabel("Number \(number)")
    }
}

/// One pinned agent in the Agents panel (`.pins li`): 40 high, the number tile, the logo tile and the name 12 apart, and the
/// x at the trailing edge that unpins it; a hairline above every row but the first.
struct AgentsPinRow: View {
    let number: Int
    let name: String
    let glyph: AgentTileGlyph
    var isFirst = false
    let unpin: () -> Void

    var body: some View {
        HStack(spacing: SpaceRole.step12) {
            OrderNumberTile(number: number)
            AgentLogoTile(name, glyph: glyph)
            Text(name)
                .typeRole(.bodyText)
                .foregroundStyle(ColorRole.ink)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            PanelRowIconButton(icon: .x, title: "Unpin \(name)", action: unpin)
        }
        .frame(height: SizeRole.listRow)
        .overlay(alignment: .top) { if !isFirst { PanelHairline() } }
        .accessibilityElement(children: .contain)
    }
}

/// The fine print under a panel list (`.fine`): 12 on a 1.45 line, `ink3`, 6 above.
struct PanelFine: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .typeRole(.quiet)
            .foregroundStyle(ColorRole.ink3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, SpaceRole.step6)
    }
}
