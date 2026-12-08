import SwiftUI

/// How a usage window keeps pace (`.mt` tone classes, Limits): on pace (`ink2` tick), behind (using it faster than time
/// passes: amber), over or at 5 % left or less (red), not judged (stale reading: `ink3`).
enum PaceTone: Hashable, Sendable, CaseIterable {
    case onPace, behind, over, stale

    /// The tone of a window from its share left and its share of time left (both 0 to 1). A stale reading is never judged.
    static func judge(leftShare: Double, timeLeftShare: Double, isStale: Bool = false) -> PaceTone {
        if isStale { return .stale }
        if leftShare <= FigureListRole.paceLowShare { return .over }
        return leftShare < timeLeftShare ? .behind : .onPace
    }

    var tick: Color {
        switch self {
        case .onPace: ColorRole.ink2
        case .behind: ColorRole.stateAttention
        case .over: ColorRole.stateCritical
        case .stale: ColorRole.ink3
        }
    }
}

/// A meter with a pace tick (`.mt`, mock S104, D43): a 6 pt `raisedSurface` capsule track, a neutral `meterFill` fill for the
/// share left, and a 2 x 14 tick at the share of time left in the tone's colour, haloed 2 pt in the fill of the row it sits on
/// (`ListRowLight`). On a selected row the track is `selectedRowTileFill` and the fill `meterFillHigh`. `big` is the panel's
/// form (`.mt.big`): 8 high, a 3 wide tick 18 tall, the selected colours always. `timeLeftShare` nil draws no tick: a window
/// whose length is not recorded, or one past its reset.
struct PaceMeter: View {
    let leftShare: Double
    let timeLeftShare: Double?
    var tone: PaceTone = .onPace
    var big = false

    @Environment(\.listRowLight) private var light

    var body: some View {
        let height = big ? FigureListRole.paceMeterBig : FigureListRole.paceMeter
        let tickWidth = big ? FigureListRole.paceTickWidthBig : FigureListRole.paceTickWidth
        let tickHeight = height + 2 * (big ? FigureListRole.paceTickOverhangBig : FigureListRole.paceTickOverhang)
        let bright = big || light.isSelected
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(bright ? ColorRole.selectedRowTileFill : ColorRole.raisedSurface)
                Capsule().fill(bright ? ColorRole.meterFillHigh : ColorRole.meterFill)
                    .frame(width: width * UsageShare.clamped(leftShare))
                if let timeLeftShare {
                    ZStack {
                        Capsule().fill(light.fill)
                            .frame(width: tickWidth + 2 * FigureListRole.paceTickHalo, height: tickHeight + 2 * FigureListRole.paceTickHalo)
                        Capsule().fill(tone.tick).frame(width: tickWidth, height: tickHeight)
                    }
                    .position(x: width * UsageShare.clamped(timeLeftShare), y: height / 2)
                }
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel("\(Int((UsageShare.clamped(leftShare) * 100).rounded()))% left")
    }
}
