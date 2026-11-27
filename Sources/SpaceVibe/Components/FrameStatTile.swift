import SwiftUI

/// A stat tile (SP-R1, SP-R2; the mock's `.tile`): a card with a small icon and a label, the figure large with its unit
/// beside it, and a line under them, which wraps to a second line in a narrow window rather than being cut (the row of tiles
/// then takes the tallest tile's height for all four; `StatTileGrid` lays them out and wraps the row to two by two before a word would be cut). The side padding is 12 so that four tiles fit a 1440 window with the wide Skills panel. The line is `ink3`; only one tile of a row sets `emphasis` (the link ink, violet), which
/// is the line that points at something to do. A figure that is not known yet is "…", never a number. The tile is one
/// accessibility element that reads "Label, figure unit, line".
struct FrameStatTile: View {
    let icon: FrameIcon
    let label: String
    /// The figure, or nil while it is being counted.
    let figure: String?
    let unit: String?
    let note: String
    var emphasis = false

    var body: some View {
        VStack(alignment: .leading, spacing: SpaceRole.step4) {
            HStack(spacing: SpaceRole.step6) {
                FrameGlyph(icon, side: SizeRole.icon14, ink: ColorRole.ink3)
                Text(label).typeRole(.quiet).foregroundStyle(ColorRole.ink2).lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline, spacing: SpaceRole.step6) {
                FigureText(figure ?? Self.pending, role: .windowFigure).foregroundStyle(ColorRole.ink).lineLimit(1)
                if let unit { Text(unit).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1) }
            }
            Text(note)
                .typeRole(.quiet)
                .foregroundStyle(emphasis ? ColorRole.link : ColorRole.ink3)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, SpaceRole.step16)
        .padding(.horizontal, SpaceRole.step12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .groupSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(label: label, figure: figure, unit: unit, note: note))
    }

    static let pending = "\u{2026}"

    /// "Never ran, 4 skills, 2 ready to decide".
    static func spoken(label: String, figure: String?, unit: String?, note: String) -> String {
        let value = [figure ?? "counting", unit].compactMap { $0 }.joined(separator: " ")
        return "\(label), \(value), \(note)"
    }
}
