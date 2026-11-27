import SwiftUI

/// A rank tile (SP-R5; the mock's `.rank .num`): the place of a skill in the most-used-first list, 24 × 22 with radius 6.
/// Ranks 1, 2 and 3 are a gold, a silver and a bronze medal with their own ink; rank 4 and below take the raised surface and
/// `ink2`; in the selected row, whose ground is that same surface, they step to `faint` and `ink` so the tile still shows (the
/// mock's `.rank li.on .num`). A skill with no rank draws nothing but keeps the room, so the names below it stay in one column. Decorative: the
/// row's label says the rank.
struct RankTile: View {
    let rank: Int?
    var isSelected = false

    init(_ rank: Int?, isSelected: Bool = false) {
        self.rank = rank
        self.isSelected = isSelected
    }

    var body: some View {
        ZStack {
            if let rank {
                CornerRoleShape(.radius(RadiusRole.step6)).fill(Self.fill(rank, isSelected: isSelected))
                FigureText(NumberWording.count(rank), role: .quietMedium)
                    .foregroundStyle(Self.ink(rank, isSelected: isSelected))
                    .lineLimit(1)
            }
        }
        .frame(width: BlockRole.rankTileWidth, height: BlockRole.rankTileHeight)
        .accessibilityHidden(true)
    }

    /// The tile's ground: the medals for 1 to 3, the raised surface after.
    static func fill(_ rank: Int, isSelected: Bool = false) -> Color {
        switch rank {
        case 1: ColorRole.rankGold
        case 2: ColorRole.rankSilver
        case 3: ColorRole.rankBronze
        default: isSelected ? ColorRole.faint : ColorRole.raisedSurface
        }
    }

    static func ink(_ rank: Int, isSelected: Bool = false) -> Color {
        switch rank {
        case 1: ColorRole.rankGoldInk
        case 2: ColorRole.rankSilverInk
        case 3: ColorRole.rankBronzeInk
        default: isSelected ? ColorRole.ink : ColorRole.ink2
        }
    }

    /// Whether the tile is a medal (ranks 1 to 3). Pure, so the tests read it.
    static func isMedal(_ rank: Int) -> Bool { (1...3).contains(rank) }
}
