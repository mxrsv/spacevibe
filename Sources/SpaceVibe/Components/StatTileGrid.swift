import SwiftUI

/// The row of stat tiles (SP-R1): four across while each tile has `minimumTileWidth`, else two rows of two. A tile's label and note
/// are never cut: the note wraps to a second line, and when even that does not fit the row wraps instead of cutting a word. Every
/// tile takes the height of the tallest, so the cards line up in a row and between the rows. Narrower than two tiles the row stays
/// two across and the tiles shrink (the window's minimum width keeps that from happening).
struct StatTileGrid: Layout {
    /// The narrowest a tile may be in the row of four (`BlockRole.statTileMinWidth`).
    static let minimumTileWidth = BlockRole.statTileMinWidth
    static let gap = SpaceRole.step12

    /// How many tiles stand side by side in `width`.
    static func columns(count: Int, width: CGFloat) -> Int {
        guard count > 2 else { return max(1, count) }
        let four = CGFloat(count) * minimumTileWidth + CGFloat(count - 1) * gap
        return width >= four ? count : 2
    }

    struct Cache {
        var columns = 1
        var tileWidth: CGFloat = 0
        var tileHeight: CGFloat = 0
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    private func measure(_ subviews: Subviews, width: CGFloat) -> Cache {
        let columns = Self.columns(count: subviews.count, width: width)
        let tileWidth = (width - CGFloat(columns - 1) * Self.gap) / CGFloat(columns)
        let height = subviews.map { $0.sizeThatFits(ProposedViewSize(width: tileWidth, height: nil)).height }.max() ?? 0
        return Cache(columns: columns, tileWidth: tileWidth, tileHeight: height)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        // No proposal (ideal size): lay out at the width of a full row of four.
        let width = proposal.width ?? CGFloat(subviews.count) * Self.minimumTileWidth + CGFloat(subviews.count - 1) * Self.gap
        cache = measure(subviews, width: width)
        let rows = (subviews.count + cache.columns - 1) / cache.columns
        return CGSize(width: width, height: CGFloat(rows) * cache.tileHeight + CGFloat(rows - 1) * Self.gap)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        guard !subviews.isEmpty else { return }
        cache = measure(subviews, width: bounds.width)
        for (index, subview) in subviews.enumerated() {
            let row = index / cache.columns, column = index % cache.columns
            let origin = CGPoint(x: bounds.minX + CGFloat(column) * (cache.tileWidth + Self.gap),
                                 y: bounds.minY + CGFloat(row) * (cache.tileHeight + Self.gap))
            subview.place(at: origin, anchor: .topLeading, proposal: ProposedViewSize(width: cache.tileWidth, height: cache.tileHeight))
        }
    }
}
