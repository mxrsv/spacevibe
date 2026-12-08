import SwiftUI

/// A filter pill (`pill(label, on)`, mock D44, S76): 32 high, padding 0 12, a 1 pt `controlBorder` capsule, 13 pt `ink2`,
/// "Name · count". On: `raisedSurface` fill and edge, `ink`, 500. Hover or keyboard focus: `hoverFill`, `hoverBorder` edge,
/// `ink` (an on pill keeps its look). The gallery draws hover through `specimenInteraction`.
struct FilterPill: View {
    let name: String
    let count: Int?
    let isOn: Bool
    let action: () -> Void

    @Environment(\.specimenInteraction) private var specimen
    @State private var isHovered = false
    @FocusState private var isFocused: Bool

    init(_ name: String, count: Int? = nil, isOn: Bool, action: @escaping () -> Void) {
        self.name = name
        self.count = count
        self.isOn = isOn
        self.action = action
    }

    /// "Name · count", the count left out when there is none.
    static func label(_ name: String, count: Int?) -> String {
        count.map { "\(name) · \($0)" } ?? name
    }

    var body: some View {
        let lit = isHovered || isFocused || specimen.contains(.hover) || specimen.contains(.focus)
        Button(action: action) {
            Text(Self.label(name, count: count))
                .typeRole(isOn ? .bodyMedium : .bodyText)
                .foregroundStyle(isOn || lit ? ColorRole.ink : ColorRole.ink2)
                .lineLimit(1)
                .pillShape(fill: isOn ? ColorRole.raisedSurface : (lit ? ColorRole.hoverFill : .clear),
                           edge: isOn ? ColorRole.raisedSurface : (lit ? ColorRole.hoverBorder : ColorRole.controlBorder))
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .focused($isFocused)
        .focusEffectDisabled()
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// The dropdown pill at the right of a filter row (`drop(label)`, mock S5): `ink` text, a 14 pt `ink3` chevron, padding 0 8
/// 0 12 (`base.css` `.pill.drop{padding-right:8px}`). Hover as the filter pill.
struct DropdownPill: View {
    let label: String
    let action: () -> Void

    @Environment(\.specimenInteraction) private var specimen
    @State private var isHovered = false
    @FocusState private var isFocused: Bool

    init(_ label: String, action: @escaping () -> Void) {
        self.label = label
        self.action = action
    }

    var body: some View {
        let lit = isHovered || isFocused || specimen.contains(.hover) || specimen.contains(.focus)
        Button(action: action) {
            HStack(spacing: SpaceRole.step6) {
                Text(label).typeRole(.bodyText).foregroundStyle(ColorRole.ink).lineLimit(1)
                FrameGlyph(.caretDown, side: SizeRole.icon14, ink: ColorRole.ink3)
            }
            .pillShape(fill: lit ? ColorRole.hoverFill : .clear, edge: lit ? ColorRole.hoverBorder : ColorRole.controlBorder,
                       trailing: SpaceRole.step8)
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .focused($isFocused)
        .focusEffectDisabled()
        .onHover { isHovered = $0 }
    }
}

private extension View {
    func pillShape(fill: Color, edge: Color, trailing: CGFloat = SpaceRole.step12) -> some View {
        padding(.leading, SpaceRole.step12)
            .padding(.trailing, trailing)
            .frame(height: SizeRole.pillHeight)
            .background(fill, in: Capsule())
            .overlay(Capsule().strokeBorder(edge, lineWidth: StrokeRole.hairline))
            .contentShape(Capsule())
    }
}

/// A tinted badge for a state that has no action (`badge(label, tone, icon)`): 24 high, padding 0 8, 6 corner, 12 pt 500,
/// an optional 12 pt icon 4 before the label. Tones amber, violet, green, red and grey (`raisedSurface`, `ink2`).
struct ToneBadge: View {
    enum Tone: CaseIterable, Hashable, Sendable {
        case amber, violet, green, red, grey

        var fill: Color {
            switch self {
            case .amber: ColorRole.attentionBadgeFill
            case .violet: ColorRole.suggestBadgeFill
            case .green: ColorRole.okBadgeFill
            case .red: ColorRole.criticalBadgeFill
            case .grey: ColorRole.raisedSurface
            }
        }

        var ink: Color {
            switch self {
            case .amber: ColorRole.stateAttention
            case .violet: ColorRole.suggestInk
            case .green: ColorRole.stateOk
            case .red: ColorRole.stateCritical
            case .grey: ColorRole.ink2
            }
        }
    }

    let label: String
    var tone: Tone = .grey
    var icon: FrameIcon?

    init(_ label: String, tone: Tone = .grey, icon: FrameIcon? = nil) {
        self.label = label
        self.tone = tone
        self.icon = icon
    }

    var body: some View {
        HStack(spacing: SpaceRole.step4) {
            if let icon { FrameGlyph(icon, side: SizeRole.icon12) }
            Text(label).typeRole(.quietMedium).lineLimit(1)
        }
        .foregroundStyle(tone.ink)
        .padding(.horizontal, SpaceRole.step8)
        .frame(height: SizeRole.badgeHeight)
        .background(tone.fill, in: CornerRoleShape(.radius(RadiusRole.step6)))
        .fixedSize()
    }
}
